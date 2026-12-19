package main

import (
	"os"

	"charm.land/lipgloss/v2"
)

// init applies the Loom white-and-emerald palette for dark terminals.
// Truecolor terminals get the exact design tokens; lipgloss downsamples the
// hex values to 256/16-color terminals automatically. NO_COLOR (any non-empty
// value) turns off all color: selection uses reverse video and bold, and
// badges keep their text so state is never conveyed by color alone.
func init() {
	noColor := os.Getenv("NO_COLOR") != ""
	var (
		brandBright = lipgloss.Color("#3FCB8E")
		green       = lipgloss.Color("#3FCB8E")
		yellow      = lipgloss.Color("#E5AE4E")
		red         = lipgloss.Color("#F2736B")
		text        = lipgloss.Color("#F1F7F3")
		muted       = lipgloss.Color("#84988E")
		panel       = lipgloss.Color("#131C18")
		panelSoft   = lipgloss.Color("#0D1512")
		border      = lipgloss.Color("#2A3731")
		onAccent    = lipgloss.Color("#04221A")
	)
	if noColor {
		plain := lipgloss.NewStyle()
		titleStyle = plain.Bold(true)
		dimStyle = plain
		goodStyle = plain.Bold(true).Padding(0, 1)
		warnStyle = plain.Bold(true).Padding(0, 1)
		badStyle = plain.Bold(true).Underline(true).Padding(0, 1)
		selStyle = plain.Bold(true).Reverse(true).Padding(0, 1)
		panelStyle = plain.Padding(1, 2)
		navStyle = plain.Width(25).Padding(1, 1).MarginRight(1).Border(lipgloss.RoundedBorder())
		contentStyle = plain.Width(74).Padding(1, 2).Border(lipgloss.RoundedBorder())
		return
	}
	titleStyle = lipgloss.NewStyle().Bold(true).Foreground(text)
	dimStyle = lipgloss.NewStyle().Foreground(muted)
	goodStyle = lipgloss.NewStyle().Bold(true).Foreground(onAccent).Background(green).Padding(0, 1)
	warnStyle = lipgloss.NewStyle().Bold(true).Foreground(lipgloss.Color("#1F1400")).Background(yellow).Padding(0, 1)
	badStyle = lipgloss.NewStyle().Bold(true).Foreground(lipgloss.Color("#2A0907")).Background(red).Padding(0, 1)
	selStyle = lipgloss.NewStyle().Bold(true).Foreground(onAccent).Background(brandBright).Padding(0, 1)
	panelStyle = lipgloss.NewStyle().Padding(1, 2).Foreground(text)
	navStyle = lipgloss.NewStyle().Width(25).Padding(1, 1).MarginRight(1).Foreground(text).Background(panelSoft).Border(lipgloss.RoundedBorder()).BorderForeground(brandBright)
	contentStyle = lipgloss.NewStyle().Width(74).Padding(1, 2).Foreground(text).Background(panel).Border(lipgloss.RoundedBorder()).BorderForeground(border)
}
