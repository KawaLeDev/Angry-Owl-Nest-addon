// Angry Owl Nest app: carries event sign-ups between the guild's Discord bot and the game's files.
//
// It never touches the game itself. It reads one block of one file of the add-on (AngryOwlNestOut),
// writes one small folder of its own (Interface/AddOns/AngryOwlNest_App), and talks to Discord
// with a key that opens one mailbox. No password, no Battle.net login, no administrator rights.
package main

import (
	"context"
	"net/http"
	"os"
	"path/filepath"
	"slices"
	"strings"
	"time"
)

// version is set when the app is built (-ldflags "-X main.version=0.1.0").
var version = "0.0.0"

func main() {
	dir, err := configDir()
	if err != nil {
		fail("The app can't save its settings: " + err.Error())
		return
	}
	quiet := slices.Contains(os.Args[1:], "--quiet") // started by Windows: no window
	running := filepath.Join(dir, "running")
	if showRunning(running, quiet) {
		return
	}
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	e := newEngine(dir, newDiscord())
	var win *window
	show := func() { openWindow(win.address) }
	win, err = newWindow(e, show, quitTray)
	if err != nil {
		fail("The app can't open its window: " + err.Error())
		return
	}
	_ = os.WriteFile(running, []byte(win.address), 0o600)
	defer os.Remove(running)
	refreshAutostart()
	go e.run(ctx)
	if !quiet {
		show()
	}
	runTray(show) // until Quit
}

// showRunning: a second start only opens the window of the first.
func showRunning(path string, quiet bool) bool {
	b, err := os.ReadFile(path)
	if err != nil || !strings.HasPrefix(string(b), "http://127.0.0.1:") {
		return false
	}
	c := &http.Client{Timeout: 2 * time.Second}
	if quiet {
		res, err := c.Get(string(b) + "status")
		if err == nil {
			res.Body.Close()
		}
		return err == nil && res.StatusCode == 200
	}
	res, err := c.Post(string(b)+"show", "", nil)
	if err == nil {
		res.Body.Close()
	}
	return err == nil && res.StatusCode == http.StatusNoContent
}
