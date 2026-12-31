package main

import (
	"fmt"
	"os"
	"os/exec"
	"regexp"
	"strconv"
	"strings"
)

const updateProxyPath = "/etc/loom/update-proxy"

func localUpdateProxy(body string) (string, error) {
	value := strings.TrimSuffix(body, "\n")
	port, ok := strings.CutPrefix(value, "http://127.0.0.1:")
	if ok && regexp.MustCompile("^[1-9][0-9]{0,4}$").MatchString(port) {
		if _, err := strconv.ParseUint(port, 10, 16); err == nil {
			return value, nil
		}
	}
	return "", fmt.Errorf("expected a loopback HTTP proxy with a valid port in %s", updateProxyPath)
}

// Network children drop privileges and inherit no shell or Git configuration.
// Only pass the operator's root-owned loopback endpoint to the transfer.
func configureUpdateProxy(cmd *exec.Cmd) error {
	info, err := os.Lstat(updateProxyPath)
	if os.IsNotExist(err) {
		return nil
	}
	if err != nil {
		return err
	}
	if err = requirePrivateRootFile(updateProxyPath); err != nil {
		return err
	}
	if info.Size() > 64 {
		return fmt.Errorf("oversized update proxy configuration")
	}
	body, err := os.ReadFile(updateProxyPath)
	if err != nil {
		return err
	}
	proxy, err := localUpdateProxy(string(body))
	if err != nil {
		return err
	}
	cmd.Env = append(cmd.Env, "https_proxy="+proxy)
	return nil
}
