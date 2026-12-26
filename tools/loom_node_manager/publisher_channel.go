package main

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"regexp"
	"strings"
	"time"
)

const publisherIndex = "https://api.github.com/repos/0800x/Loom/releases?per_page=30"

var publisherTag = regexp.MustCompile(`^node-manager-[0-9]+\.[0-9]+\.[0-9]+-([a-f0-9]{12})$`)

type nodePublication struct {
	Tag       string    `json:"tag_name"`
	Draft     bool      `json:"draft"`
	Published time.Time `json:"published_at"`
	Assets    []struct {
		Name string `json:"name"`
	} `json:"assets"`
}

// Only the fixed publisher can select the channel. Never follow URLs supplied
// by release descriptions or use a client preview as a server update.
func latestNodeTag(body []byte) (string, error) {
	var releases []nodePublication
	if len(body) > 4<<20 || json.Unmarshal(body, &releases) != nil {
		return "", fmt.Errorf("invalid GitHub release list")
	}
	var latest nodePublication
	for _, r := range releases {
		if !r.Draft && publisherTag.MatchString(r.Tag) && r.Published.After(latest.Published) {
			latest = r
		}
	}
	for _, asset := range latest.Assets {
		if asset.Name == "node-channel.json" {
			return latest.Tag, nil
		}
	}
	return "", fmt.Errorf("no published Node channel in recent releases")
}

func publisherChannelURL(tag string) string {
	if !publisherTag.MatchString(tag) {
		return ""
	}
	return "https://github.com/0800x/Loom/releases/download/" + tag + "/node-channel.json"
}

const updatePolicyPath = "/etc/loom/update-policy"

type publisherRelease struct {
	Schema     int    `json:"schema"`
	Repository string `json:"repository"`
	Branch     string `json:"branch"`
	Revision   string `json:"revision"`
	SHA256     string `json:"sha256"`
	Sequence   uint64 `json:"sequence"`
}
type publisherInstall struct {
	Revision string `json:"revision"`
	Sequence uint64 `json:"sequence"`
}

func parsePublisherRelease(body []byte) (publisherRelease, error) {
	var release publisherRelease
	if len(body) > 4096 {
		return release, fmt.Errorf("publisher metadata exceeds the size limit")
	}
	decoder := json.NewDecoder(bytes.NewReader(body))
	decoder.DisallowUnknownFields()
	if err := decoder.Decode(&release); err != nil {
		return release, fmt.Errorf("invalid publisher metadata: check the Node release channel and manager version")
	}
	if decoder.Decode(&struct{}{}) != io.EOF || release.Schema != 1 || release.Repository != defaultUpdateRepository || release.Branch != defaultUpdateBranch || !regexp.MustCompile(`^[a-f0-9]{40}$`).MatchString(release.Revision) || !regexp.MustCompile(`^[a-f0-9]{64}$`).MatchString(release.SHA256) || release.Sequence == 0 {
		return release, fmt.Errorf("publisher metadata does not identify an approved Loom source")
	}
	return release, nil
}

func publisherPolicyEnabled(path string) (bool, error) {
	if _, err := os.Lstat(path); os.IsNotExist(err) {
		return false, nil
	}
	if err := requirePrivateRootFile(path); err != nil {
		return false, err
	}
	body, err := os.ReadFile(path)
	if err != nil {
		return false, err
	}
	switch strings.TrimSpace(string(body)) {
	case "publisher":
		return true, nil
	case "operator":
		return false, nil
	default:
		return false, fmt.Errorf("invalid protected update policy")
	}
}

func fetchPublisherBytes(ctx context.Context, url string, limit int) ([]byte, error) {
	cmd := updateCommand(ctx, "curl", "--disable", "--proto", "=https", "--proto-redir", "=https", "--tlsv1.2", "--fail", "--silent", "--show-error", "--max-time", "12", "--max-filesize", fmt.Sprint(limit), "--location", "--max-redirs", "3", url)
	cmd.Dir = "/"
	if err := dropUpdatePrivileges(cmd); err != nil {
		return nil, err
	}
	out, err := cmd.StdoutPipe()
	if err != nil {
		return nil, err
	}
	if err = cmd.Start(); err != nil {
		return nil, err
	}
	body, readErr := io.ReadAll(io.LimitReader(out, int64(limit)+1))
	_ = out.Close()
	if err = cmd.Wait(); err != nil || readErr != nil || len(body) > limit {
		return nil, fmt.Errorf("publisher request failed")
	}
	return body, nil
}

func fetchPublisherRelease() (publisherRelease, error) {
	if !validCommit(buildCommit) {
		return publisherRelease{}, fmt.Errorf("this Manager build has no immutable source revision")
	}
	ctx, cancel := context.WithTimeout(context.Background(), 20*time.Second)
	defer cancel()
	index, err := fetchPublisherBytes(ctx, publisherIndex, 4<<20)
	if err != nil {
		return publisherRelease{}, fmt.Errorf("GitHub release list unavailable; retry later")
	}
	tag, err := latestNodeTag(index)
	if err != nil {
		return publisherRelease{}, err
	}
	body, err := fetchPublisherBytes(ctx, publisherChannelURL(tag), 4096)
	if err != nil {
		return publisherRelease{}, fmt.Errorf("Node channel download unavailable")
	}
	release, err := parsePublisherRelease(body)
	if err != nil {
		return publisherRelease{}, err
	}
	if !strings.HasSuffix(tag, "-"+release.Revision[:12]) {
		return publisherRelease{}, fmt.Errorf("publisher revision does not match Node tag")
	}
	return release, nil
}

func readPublisherInstall(home string) (publisherInstall, error) {
	var record publisherInstall
	path := filepath.Join(home, ".loom-publisher-state")
	if _, err := os.Lstat(path); os.IsNotExist(err) {
		return record, nil
	}
	if err := requirePrivateRootFile(path); err != nil {
		return record, err
	}
	body, err := os.ReadFile(path)
	if err != nil {
		return record, err
	}
	if json.Unmarshal(body, &record) != nil || !validCommit(record.Revision) || record.Sequence == 0 {
		return record, fmt.Errorf("invalid protected publisher state")
	}
	return record, nil
}
func validatePublisherSelection(release publisherRelease, installed publisherInstall) error {
	if installed.Sequence > release.Sequence || (installed.Sequence == release.Sequence && installed.Revision != "" && installed.Revision != release.Revision) {
		return fmt.Errorf("publisher metadata is older than this installation; downgrade refused")
	}
	return nil
}
func recordPublisherInstall(home, revision string, sequence uint64) error {
	if !validCommit(revision) || sequence == 0 {
		return fmt.Errorf("invalid installed publisher revision")
	}
	previous, err := readPublisherInstall(home)
	if err != nil {
		return err
	}
	if previous.Sequence > sequence {
		sequence = previous.Sequence
	}
	body, _ := json.Marshal(publisherInstall{Revision: revision, Sequence: sequence})
	return writeFileAtomic(filepath.Join(home, ".loom-publisher-state"), append(body, '\n'), 0600)
}

func selectPublisherRelease(mgr manager, status updateStatus, release publisherRelease) (updateStatus, error) {
	installed, err := readPublisherInstall(mgr.home)
	if err != nil {
		return status, err
	}
	if err = validatePublisherSelection(release, installed); err != nil {
		return status, err
	}
	status.AvailableCommit = release.Revision
	status.SourceDigest = release.SHA256
	status.PublisherSequence = release.Sequence
	status.Detail = "Trusted publisher channel (HTTPS); installation requires your explicit action"
	return status, nil
}

func selectedUpdateDigest(mgr manager, status updateStatus) (string, error) {
	enabled, err := publisherPolicyEnabled(updatePolicyPath)
	if err != nil {
		return "", err
	}
	if !enabled {
		return approvedReleaseDigest("/etc/loom/approved-releases", status.Repository, status.AvailableCommit)
	}
	if status.Repository != defaultUpdateRepository || status.Branch != defaultUpdateBranch || status.PublisherSequence == 0 || !regexp.MustCompile(`^[a-f0-9]{64}$`).MatchString(status.SourceDigest) {
		return "", fmt.Errorf("selected update lacks trusted publisher metadata")
	}
	release := publisherRelease{Revision: status.AvailableCommit, Sequence: status.PublisherSequence}
	installed, err := readPublisherInstall(mgr.home)
	if err != nil {
		return "", err
	}
	if err = validatePublisherSelection(release, installed); err != nil {
		return "", err
	}
	return status.SourceDigest, nil
}
