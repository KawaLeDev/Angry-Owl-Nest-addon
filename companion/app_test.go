package main

import (
	"context"
	"encoding/base64"
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"runtime"
	"slices"
	"strings"
	"testing"
	"time"
)

const (
	event  = `[Nest] Event {A1;E;discord#1766400000;raid;t7q84g;50;k;1o;1;0;t7o2yo;Hyjal "Summit" \o/}`
	answer = `[Nest] Éloïse D'Arc: yes (dps) {A1;S;discord#1766400000;t7q84g;éloïse-d'arc;;ROGUE;dps;yes;t7o31g;}`
)

func fakeGame(t *testing.T) string {
	t.Helper()
	game := filepath.Join(t.TempDir(), "World of Warcraft [EU]", "_forever_")
	put(t, filepath.Join(game, "Interface", "AddOns", addon, addon+".toc"), "## Interface: 16001\r\n## Title: x\r\n## Version: 0.49.0\r\n")
	return game
}

func put(t *testing.T, path, text string) {
	t.Helper()
	if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(path, []byte(text), 0o644); err != nil {
		t.Fatal(err)
	}
}

func code(guild string) string {
	return "NEST1.900000000000000001." + strings.Repeat("tok-_", 12) + ".900000000000000002." + base64.RawURLEncoding.EncodeToString([]byte(guild))
}

func TestLines(t *testing.T) {
	for _, s := range []string{event, answer} {
		if !goodLine(s) {
			t.Errorf("refused: %s", s)
		}
	}
	for _, s := range []string{"", "hello", "[Nest] x {A1;X;1}", event + " os.exit()", "[Nest] a|b {A1;S;1}", "[Nest] a\nb {A1;S;1}", "[Nest] {A1;S;" + strings.Repeat("x", 250) + "}", "[Nest] \xff{A1;S;1}"} {
		if goodLine(s) {
			t.Errorf("accepted: %q", s)
		}
	}
	if got := luaString("a\"b\\c\nd]]"); got != `"a\"b\\c d]]"` {
		t.Error(got)
	}
	if _, ok := parseFile("NEST-APP 2\n" + event); ok {
		t.Error("an unknown format must be refused")
	}
}

func TestVersions(t *testing.T) {
	for _, c := range []struct {
		a, b string
		want bool
	}{{"0.9.0", "0.10.0", true}, {"0.50.0", "0.50.0", false}, {"0.50.0", "0.49.0", false}, {"0.50.0-dev3", "0.50.0", true}, {"0.50.0", "", false}} {
		if newer(c.a, c.b) != c.want {
			t.Errorf("newer(%q, %q)", c.a, c.b)
		}
	}
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		_, _ = io.WriteString(w, `[{"tag_name":"dev","prerelease":true},{"tag_name":"app-v0.1.1"},{"tag_name":"v0.51.0","draft":true},{"tag_name":"v0.50.0"},{"tag_name":"early-access"},{"tag_name":"v0.49.0"}]`)
	}))
	defer srv.Close()
	if a, p := latest(context.Background(), srv.URL); a != "0.50.0" || p != "0.1.1" {
		t.Errorf("latest: %q %q", a, p)
	}
}

func TestCode(t *testing.T) {
	k, err := parseCode(" `" + code("Angry Owl") + "`\n")
	if err != nil || k.guild != "Angry Owl" || k.hook != "900000000000000001" {
		t.Fatal(k, err)
	}
	for _, s := range []string{"", "NEST1", code("Angry Owl")[:60], strings.Replace(code("x"), "tok", "../", 1), "https://discord.com/api/webhooks/1/2"} {
		if _, err := parseCode(s); err == nil {
			t.Errorf("accepted: %q", s)
		}
	}
}

func TestGameFolder(t *testing.T) {
	game := fakeGame(t)
	for _, p := range []string{game, filepath.Dir(game), filepath.Join(game, "Interface", "AddOns"), `"` + game + `"`} {
		if got, err := cleanGame(p); err != nil || got != game {
			t.Errorf("%s: %s %v", p, got, err)
		}
	}
	if _, err := cleanGame(t.TempDir()); err == nil {
		t.Error("an unrelated folder must be refused")
	}
	if _, err := writeInbox(t.TempDir(), "Angry Owl", nil); err == nil {
		t.Error("no add-on, no file")
	}
}

func TestReadOut(t *testing.T) {
	esc := strings.NewReplacer(`\`, `\\`, `"`, `\"`)
	block := "AngryOwlNestDB = {\r\n[\"note\"] = \"AngryOwlNestOut = {\",\r\n}\r\nAngryOwlNestOut = {\r\n" +
		"\"guild:angry owl\", -- [1]\r\n\"" + esc.Replace(event) + "\",\r\n[3] = \"" + answer + "\",\r\n\"junk\",\r\n}\r\nOther = {\r\n\"" + answer + "\",\r\n}\r\n"
	if got := readOut(block, "Angry Owl"); !slices.Equal(got, []string{event, answer}) {
		t.Errorf("%q", got)
	}
	if got := readOut(block, "Other Guild"); got != nil {
		t.Error("another guild's lines must stay on this PC")
	}
}

// The whole trip, with a stand-in Discord.
func TestEngine(t *testing.T) {
	game := fakeGame(t)
	mailbox, file, revoked := header+"\n"+event+"\nos.execute('x')\n"+answer+"\n", "1", false
	downloads, sent := 0, []string{}
	var srv *httptest.Server
	srv = httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch {
		case strings.HasPrefix(r.URL.Path, "/files/"):
			downloads++
			_, _ = io.WriteString(w, mailbox)
		case revoked:
			w.WriteHeader(404)
		case r.Method == "GET":
			_, _ = io.WriteString(w, `{"attachments":[{"id":"`+file+`","filename":"discord.txt","url":"`+srv.URL+`/files/x"}]}`)
		default:
			f, _, err := r.FormFile("files[0]")
			if err != nil {
				t.Error(err)
				return
			}
			b, _ := io.ReadAll(f)
			sent = append(sent, string(b))
			_, _ = io.WriteString(w, `{}`)
		}
	}))
	defer srv.Close()
	dir := t.TempDir()
	dc := newDiscord()
	dc.api, dc.files = srv.URL, srv.URL+"/files/"
	e := newEngine(dir, dc)
	ctx := context.Background()

	if err := e.set(ctx, game, "nonsense", false); err != errBadCode {
		t.Fatal(err)
	}
	if err := e.set(ctx, filepath.Dir(game), code("Angry Owl"), false); err != nil {
		t.Fatal(err)
	}
	e.fromDiscord(ctx)
	inbox := filepath.Join(game, "Interface", "AddOns", bridge, "Inbox.lua")
	b, err := os.ReadFile(inbox)
	if err != nil || strings.Contains(string(b), "os.execute") || !strings.Contains(string(b), `Hyjal \"Summit\" \\o/`) || !strings.Contains(string(b), "éloïse-d'arc") {
		t.Fatalf("%v %s", err, b)
	}
	if out := os.Getenv("NEST_INBOX"); out != "" { // for a check with a real Lua
		_ = os.WriteFile(out, b, 0o644)
	}
	toc, _ := os.ReadFile(filepath.Join(filepath.Dir(inbox), bridge+".toc"))
	if !strings.Contains(string(toc), "## Interface: 16001\n") {
		t.Errorf("%s", toc)
	}
	had := downloads
	os.Remove(inbox)
	e.fromDiscord(ctx)
	if downloads != had {
		t.Error("the same file must not be downloaded again")
	}
	if _, err := os.Stat(inbox); err != nil {
		t.Error("a deleted file must come back")
	}

	// The game wrote its file.
	sv := filepath.Join(game, "WTF", "Account", "123#1", "SavedVariables", addon+".lua")
	write := func(age time.Duration, lines ...string) {
		put(t, sv, "AngryOwlNestOut = {\n\"guild:Angry Owl\",\n\""+strings.Join(lines, "\",\n\"")+"\",\n}\n")
		when := time.Now().Add(-age)
		_ = os.Chtimes(sv, when, when)
	}
	second := strings.Replace(answer, "t7o31g", "t7o999", 1)
	write(time.Second/2, answer)
	e.fromGame(ctx)
	if len(sent) != 0 {
		t.Error("a file just written may not be complete")
	}
	write(time.Minute, answer)
	e.fromGame(ctx)
	e.fromGame(ctx)
	write(30*time.Second, answer, second)
	e.fromGame(ctx)
	if want := []string{header + "\n" + answer + "\n", header + "\n" + second + "\n"}; !slices.Equal(sent, want) {
		t.Errorf("only what is new goes out: %q", sent)
	}
	// After a restart: connected, nothing sent twice.
	e = newEngine(dir, dc)
	if s := e.status(); !s.Connected || s.Guild != "Angry Owl" || s.Game != game {
		t.Errorf("%+v", s)
	}
	e.fromGame(ctx)
	if len(sent) != 2 {
		t.Error("sent again after a restart")
	}
	revoked = true
	e.fromDiscord(ctx)
	if s := e.status(); s.Error != errRevoked.Error() {
		t.Errorf("%+v", s)
	}
}

func TestErrorsHideTheKey(t *testing.T) {
	dc := newDiscord()
	dc.api = "http://127.0.0.1:1"
	k, _ := parseCode(code("x"))
	if _, _, err := dc.fetch(context.Background(), k, ""); err == nil || strings.Contains(err.Error(), "tok") {
		t.Error(err)
	}
}

func TestWindowIsPrivate(t *testing.T) {
	w, err := newWindow(newEngine(t.TempDir(), newDiscord()), func() {}, func() {})
	if err != nil {
		t.Fatal(err)
	}
	defer w.server.Close()
	get := func(address, host, origin string) int {
		r, _ := http.NewRequest("GET", address, nil)
		r.Host = host
		if origin != "" {
			r.Header.Set("Origin", origin)
		}
		res, err := http.DefaultClient.Do(r)
		if err != nil {
			t.Fatal(err)
		}
		res.Body.Close()
		return res.StatusCode
	}
	root := w.address[:strings.Index(w.address[8:], "/")+9]
	for _, c := range []struct {
		address, host, origin string
		want                  int
	}{
		{w.address, "", "", 200}, {w.address + "status", "", "", 200}, {root, "", "", 404}, {root + "status", "", "", 404},
		{w.address + "status", "evil.example", "", 404}, {w.address + "status", "", "https://evil.example", 404},
	} {
		if got := get(c.address, c.host, c.origin); got != c.want {
			t.Errorf("%+v: %d", c, got)
		}
	}
}

// The code is kept encrypted by Windows, and still opens after a restart.
func TestProtect(t *testing.T) {
	sealed, err := protect([]byte("secret-code"))
	if err != nil {
		t.Fatal(err)
	}
	if runtime.GOOS == "windows" && strings.Contains(string(sealed), "secret") {
		t.Error("not encrypted")
	}
	if b, err := unprotect(sealed); err != nil || string(b) != "secret-code" {
		t.Error(string(b), err)
	}
}
