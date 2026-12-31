package main

import (
	"fmt"
	"strconv"
	"strings"
)

// Only parse bounded numeric records from the preview helper. Never display
// raw subprocess output in the terminal or retain installer logs in memory.
type previewProgressWriter struct {
	report   func(updateProgress)
	line     []byte
	overflow bool
	locked   bool
}

func (w *previewProgressWriter) Write(p []byte) (int, error) {
	for _, b := range p {
		if b == '\n' {
			if !w.overflow {
				w.consume(string(w.line))
			}
			w.line = w.line[:0]
			w.overflow = false
		} else if len(w.line) < 128 {
			w.line = append(w.line, b)
		} else {
			w.overflow = true
		}
	}
	return len(p), nil
}

func (w *previewProgressWriter) consume(line string) {
	switch line {
	case "LOOM_PROGRESS locked":
		w.locked = true
	case "LOOM_PROGRESS start":
		reportUpdateProgress(w.report, 20, "Downloading update archive")
	case "LOOM_PROGRESS retry":
		reportUpdateProgress(w.report, 20, "Download interrupted, retrying")
	case "LOOM_PROGRESS verified":
		reportUpdateProgress(w.report, 80, "Checksum verified, extracting")
	case "LOOM_PROGRESS check":
		reportUpdateProgress(w.report, 85, "Checking installation")
	case "LOOM_PROGRESS install":
		reportUpdateProgress(w.report, 90, "Installing and checking Node health")
	default:
		fields := strings.Fields(line)
		if len(fields) != 5 || fields[0] != "LOOM_PROGRESS" || fields[1] != "bytes" {
			return
		}
		n, e1 := strconv.ParseUint(fields[2], 10, 32)
		total, e2 := strconv.ParseUint(fields[3], 10, 32)
		rate, e3 := strconv.ParseUint(fields[4], 10, 48)
		if e1 != nil || e2 != nil || e3 != nil || total > 320<<20 || n > 320<<20 || (total > 0 && n > total) {
			return
		}
		percent := 20
		label := fmt.Sprintf("%.1f MiB", float64(n)/(1<<20))
		if total > 0 {
			percent += int(n * 59 / total)
			label = fmt.Sprintf("%.1f/%.1f MiB", float64(n)/(1<<20), float64(total)/(1<<20))
		}
		if rate > 0 {
			label += fmt.Sprintf(" %.2f MiB/s", float64(rate)/(1<<20))
			if total > 0 {
				label += fmt.Sprintf(" ETA %ds", (total-n+rate-1)/rate)
			}
		}
		reportUpdateProgress(w.report, percent, label)
	}
}
