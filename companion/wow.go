package main

import (
	"errors"
	"os"
	"path/filepath"
	"regexp"
	"strconv"
	"strings"
	"time"
)

const (
	addon  = "AngryOwlNest"
	bridge = "AngryOwlNest_App" // our own small add-on folder: updates of the add-on never touch it
	oldest = 14 * 24 * time.Hour
)

// cleanGame turns the folder a player points at into the "_forever_" folder.
// It accepts World of Warcraft, _forever_, or anything below it.
func cleanGame(dir string) (string, error) {
	dir = strings.Trim(strings.TrimSpace(dir), `"`)
	if dir == "" {
		return "", errors.New("The game folder is missing.")
	}
	for d := filepath.Clean(dir); ; d = filepath.Dir(d) {
		if strings.EqualFold(filepath.Base(d), "_forever_") && isDir(d) {
			return d, nil
		}
		if f := filepath.Join(d, "_forever_"); isDir(f) {
			return f, nil
		}
		if filepath.Dir(d) == d {
			return "", errors.New("WoW Forever is not in this folder. Pick the World of Warcraft folder.")
		}
	}
}

// findGame looks where the game usually is.
func findGame() string {
	list := registryFolders()
	for _, drive := range "CDEFGH" {
		for _, p := range []string{`World of Warcraft`, `Program Files (x86)\World of Warcraft`, `Program Files\World of Warcraft`, `Games\World of Warcraft`, `Jeux\World of Warcraft`} {
			list = append(list, string(drive)+`:\`+p)
		}
	}
	for _, p := range list {
		if p == "" {
			continue
		}
		if g, err := cleanGame(p); err == nil {
			return g
		}
	}
	return ""
}

func isDir(p string) bool { st, err := os.Stat(p); return err == nil && st.IsDir() }

// tocValue reads one "## Name: value" of the installed add-on.
func tocValue(game, name string) string {
	b, err := os.ReadFile(filepath.Join(game, "Interface", "AddOns", addon, addon+".toc"))
	if err != nil {
		return ""
	}
	m := regexp.MustCompile(`(?m)^## ` + name + `:[ \t]*([^\r\n]*)`).FindSubmatch(b)
	if m == nil {
		return ""
	}
	return strings.TrimSpace(string(m[1]))
}

// writeInbox puts the lines where the add-on reads them, in our own folder.
// The game loads it at login or /reload. True = the file changed.
func writeInbox(game, guild string, lines []string) (bool, error) {
	if tocValue(game, "Version") == "" {
		return false, errors.New("The Angry Owl Nest add-on is not installed in this game folder.")
	}
	face := tocValue(game, "Interface")
	if !regexp.MustCompile(`^[0-9]+(, ?[0-9]+)*$`).MatchString(face) {
		return false, errors.New("The Angry Owl Nest add-on looks damaged: install it again.")
	}
	dir := filepath.Join(game, "Interface", "AddOns", bridge)
	if err := os.MkdirAll(dir, 0o755); err != nil {
		return false, err
	}
	toc := "## Interface: " + face + "\n## Title: Angry Owl Nest: Windows app\n" +
		"## Notes: Written by the Angry Owl Nest app: sign-ups from Discord. Data only.\n\nInbox.lua\n"
	if _, err := replaceFile(filepath.Join(dir, bridge+".toc"), toc); err != nil {
		return false, err
	}
	var b strings.Builder
	b.WriteString("-- Written by the Angry Owl Nest app. Data only: the add-on checks every line.\n")
	b.WriteString("AngryOwlNestInbox = {\n    guild = " + luaString(guild) + ",\n    lines = {\n")
	for _, l := range lines {
		if goodLine(l) {
			b.WriteString("        " + luaString(l) + ",\n")
		}
	}
	b.WriteString("    },\n}\n")
	return replaceFile(filepath.Join(dir, "Inbox.lua"), b.String())
}

// replaceFile swaps the whole file at once: the game never sees half of it.
func replaceFile(path, text string) (bool, error) {
	if old, err := os.ReadFile(path); err == nil && string(old) == text {
		return false, nil
	}
	tmp := path + ".new"
	if err := os.WriteFile(tmp, []byte(text), 0o644); err != nil {
		return false, err
	}
	if err := os.Rename(tmp, path); err != nil {
		os.Remove(tmp)
		return false, err
	}
	return true, nil
}

// outFiles lists the add-on's saved files, one per game account, used lately.
func outFiles(game string) map[string]time.Time {
	out := map[string]time.Time{}
	list, _ := filepath.Glob(filepath.Join(globSafe(game), "WTF", "Account", "*", "SavedVariables", addon+".lua"))
	for _, p := range list {
		if st, err := os.Stat(p); err == nil && time.Since(st.ModTime()) < oldest {
			out[p] = st.ModTime()
		}
	}
	return out
}

// filepath.Glob would read [ ] in a folder's name as a pattern. (On Windows "\" is no escape.)
func globSafe(p string) string { return strings.ReplaceAll(p, "[", "[[]") }

var savedString = regexp.MustCompile(`^\s*(?:\[\d+\] = )?"((?:[^"\\]|\\.)*)",?(?:\s*--.*)?\s*$`)

// readOut takes only the block "AngryOwlNestOut" of a saved file: the lines
// the add-on left for us. The rest of the file is never used.
func readOut(text, guild string) []string {
	const start = "AngryOwlNestOut = {"
	in, first := false, true
	var out []string
	for _, row := range strings.Split(strings.ReplaceAll(text, "\r", ""), "\n") {
		if !in {
			in = row == start
			continue
		}
		if row == "}" {
			break
		}
		m := savedString.FindStringSubmatch(row)
		if m == nil {
			continue
		}
		s := strings.NewReplacer(`\\`, `\`, `\"`, `"`).Replace(m[1])
		if first {
			if !strings.EqualFold(s, "guild:"+guild) {
				return nil
			}
			first = false
		} else if goodLine(s) {
			out = append(out, s)
		}
	}
	return out
}

// newer tells whether version b ("0.50.0") comes after version a. A test build "0.50.0-dev3" comes before 0.50.0.
func newer(a, b string) bool {
	na, preA := versionParts(a)
	nb, preB := versionParts(b)
	for i := range na {
		if na[i] != nb[i] {
			return nb[i] > na[i]
		}
	}
	return preA && !preB
}

func versionParts(v string) (n [3]int, pre bool) {
	v, _, pre = strings.Cut(strings.TrimPrefix(v, "v"), "-")
	for i, p := range strings.SplitN(v, ".", 3) {
		n[i], _ = strconv.Atoi(p)
	}
	return
}
