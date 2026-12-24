package main

import (
	"regexp"
	"strings"
	"unicode/utf8"
)

// header is the first line of both files exchanged with the bot.
const header = "NEST-APP 1"

const (
	maxFile  = 256 * 1024
	maxLines = 1000
	lineMax  = 255
)

// A line of the add-on and the bot: readable words, then the data in braces.
// Nothing else ever goes from the Internet to a game file, or from the game to Discord.
var lineShape = regexp.MustCompile(`^\[Nest\] [^{}|[:cntrl:]]*\{A1;[SE];[^{}|[:cntrl:]]+\}$`)

func goodLine(s string) bool {
	return len(s) <= lineMax && utf8.ValidString(s) && lineShape.MatchString(s)
}

// parseFile reads the bot's file: the header, then one line per change.
func parseFile(text string) ([]string, bool) {
	rows := strings.Split(strings.ReplaceAll(text, "\r", ""), "\n")
	if rows[0] != header {
		return nil, false
	}
	out := []string{}
	for _, r := range rows[1:] {
		if goodLine(r) && len(out) < maxLines {
			out = append(out, r)
		}
	}
	return out, true
}

// luaString writes s as a Lua string that can hold nothing but text.
func luaString(s string) string {
	var b strings.Builder
	b.WriteByte('"')
	for i := 0; i < len(s); i++ {
		switch c := s[i]; {
		case c == '"' || c == '\\':
			b.WriteByte('\\')
			b.WriteByte(c)
		case c < 32 || c == 127:
			b.WriteByte(' ')
		default:
			b.WriteByte(c)
		}
	}
	b.WriteByte('"')
	return b.String()
}
