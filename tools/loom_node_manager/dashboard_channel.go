package main

import (
	"context"
	"errors"
	"os"
	"os/exec"
	"regexp"
	"runtime"
	"strings"
	"time"
)

var previewLine = regexp.MustCompile("^Available (v[0-9]+[.][0-9]+[.][0-9]+|preview-[0-9]+[.][0-9]+[.][0-9]+-[0-9a-f]{12}) • Loom-Node-[0-9.]+-Manager-[0-9.]+-linux-(amd64|arm64)[.]zip$")

func previewResult(status updateStatus, line string) updateStatus {
	status.State = "preview_failed"
	status.Detail = "Check access to GitHub and publisher policy with sudo loom update --check"
	if line == "No newer Linux preview available" {
		status.State = "preview_current"
		status.Detail = "No newer Linux preview available."
	} else if parts := previewLine.FindStringSubmatch(line); parts != nil {
		status.State = "preview_available"
		status.AvailableVersion = parts[1]
		status.Detail = parts[1] + " ready. Back up the node, then run sudo loom update."
	}
	return status
}

// Preview upgrades have their own digest and policy checks. Never pass a
// preview tag to the manager's production installer.
func checkDashboardUpdate(mgr manager) updateStatus {
	const track = "/etc/loom/preview-updates"
	if runtime.GOOS != "linux" || mgr.home != "/opt/loom-node" {
		return checkNodeUpdate(mgr)
	}
	if _, err := os.Lstat(track); os.IsNotExist(err) {
		return checkNodeUpdate(mgr)
	}
	status := updateStatus{InstalledVersion: version, InstalledCommit: knownBuildCommit()}
	if !trustedPreviewChecker() {
		return previewResult(status, "")
	}
	ctx, cancel := context.WithTimeout(context.Background(), 35*time.Second)
	defer cancel()
	cmd := exec.CommandContext(ctx, "/usr/bin/python3", "-I", "/opt/loom-node/bin/preview-update.py", "check")
	cmd.Env = []string{"PATH=/usr/sbin:/usr/bin:/sbin:/bin", "HOME=/root"}
	cmd.Dir = "/"
	out, err := cmd.Output()
	if err != nil {
		return previewResult(status, "")
	}
	return previewResult(status, strings.TrimSpace(string(out)))
}

func installSelectedPreview(mgr manager, selected updateStatus, report func(updateProgress)) (updateStatus, error) {
	failed := selected
	failed.State = "preview_failed"
	if mgr.home != "/opt/loom-node" || !trustedPreviewChecker() || selected.AvailableVersion == "" {
		return failed, errors.New("trusted preview updater required")
	}
	cmd := exec.Command("/usr/bin/python3", "-I", "/opt/loom-node/bin/preview-update.py", "install", selected.AvailableVersion)
	cmd.Env = []string{"PATH=/usr/sbin:/usr/bin:/sbin:/bin", "HOME=/root"}
	cmd.Dir = "/"
	cmd.Env = append(cmd.Env, "LOOM_UPDATE_PROGRESS=1")
	tracker := &previewProgressWriter{report: report}
	cmd.Stdout = tracker
	if err := cmd.Run(); err != nil {
		if tracker.locked {
			return failed, errors.New("another Loom update is running. Wait for it to finish")
		}
		return failed, errors.New("preview update failed; run sudo loom update --check and sudo loom doctor")
	}
	selected.State = "preview_current"
	return selected, nil
}
