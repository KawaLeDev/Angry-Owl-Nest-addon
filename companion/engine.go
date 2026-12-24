package main

import (
	"context"
	"errors"
	"os"
	"slices"
	"sync"
	"time"
)

const (
	pollDiscord = time.Minute
	pollGame    = 5 * time.Second
	pollVersion = 6 * time.Hour
	releases    = "https://api.github.com/repos/KawaLeDev/Angry-Owl-Nest-addon/releases?per_page=30"
)

// status is what the window shows.
type status struct {
	Version    string `json:"version"`
	Game       string `json:"game"`
	GameError  string `json:"gameError"`
	Addon      string `json:"addon"`
	AddonNew   string `json:"addonNew"`
	AppNew     string `json:"appNew"`
	Connected  bool   `json:"connected"`
	Guild      string `json:"guild"`
	Error      string `json:"error"`
	Checked    int64  `json:"checked"`
	Brought    int64  `json:"brought"`
	BroughtN   int    `json:"broughtN"`
	Carried    int64  `json:"carried"`
	CarriedN   int    `json:"carriedN"`
	Autostart  bool   `json:"autostart"`
	CanAutorun bool   `json:"canAutorun"`
}

// engine carries the files both ways. One goroutine does the work; mu guards what the window reads.
type engine struct {
	dir string
	dc  *discord

	mu     sync.Mutex
	save   saved
	key    *key
	st     status
	seen   string   // the bot's file we have
	lines  []string // its lines
	mtimes map[string]time.Time
	retry  time.Time // after a failed send
	wake   chan struct{}
}

func newEngine(dir string, dc *discord) *engine {
	e := &engine{dir: dir, dc: dc, save: loadSaved(dir), mtimes: map[string]time.Time{}, wake: make(chan struct{}, 1)}
	if e.save.Game == "" {
		e.save.Game = findGame()
	}
	if len(e.save.Code) > 0 {
		if b, err := unprotect(e.save.Code); err == nil {
			if k, err := parseCode(string(b)); err == nil {
				e.key = &k
			}
		}
		if e.key == nil {
			e.st.Error = "The saved code can't be read on this PC. Paste it again."
		}
	}
	return e
}

func (e *engine) status() status {
	e.mu.Lock()
	defer e.mu.Unlock()
	s := e.st
	s.Version, s.Game, s.Connected = version, e.save.Game, e.key != nil
	if e.key != nil {
		s.Guild = e.key.guild
	}
	s.Addon = tocValue(e.save.Game, "Version")
	if s.Addon == "" || !newer(s.Addon, s.AddonNew) {
		s.AddonNew = ""
	}
	if !newer(version, s.AppNew) {
		s.AppNew = ""
	}
	s.Autostart, s.CanAutorun = autostart(), canAutorun
	return s
}

// set applies the window's Save button. An empty code keeps the one we have. Nothing is kept unless all of it is good.
func (e *engine) set(ctx context.Context, game, code string, auto bool) error {
	game, err := cleanGame(game)
	if err != nil {
		return err
	}
	if tocValue(game, "Version") == "" {
		return errors.New("The Angry Owl Nest add-on is not in this game folder. Install it first, with CurseForge.")
	}
	var k *key
	var sealed []byte
	if code != "" {
		n, err := parseCode(code)
		if err != nil {
			return err
		}
		if _, _, err := e.dc.fetch(ctx, n, ""); err != nil {
			return err
		}
		if sealed, err = protect([]byte(code)); err != nil {
			return errors.New("Windows could not protect the code: " + err.Error())
		}
		k = &n
	}
	if err := setAutostart(auto); err != nil {
		return errors.New("Windows refused to start the app by itself: " + err.Error())
	}
	e.mu.Lock()
	defer e.mu.Unlock()
	next := e.save
	next.Game = game
	if k != nil {
		next.Code, next.Sent = sealed, nil
	}
	if err := next.store(e.dir); err != nil {
		return err
	}
	e.save = next
	if k != nil {
		e.key = k
	}
	e.seen, e.lines, e.mtimes, e.st.Error = "", nil, map[string]time.Time{}, ""
	select {
	case e.wake <- struct{}{}:
	default:
	}
	return nil
}

func (e *engine) run(ctx context.Context) {
	var nextDiscord, nextVersion time.Time
	tick := time.NewTicker(pollGame)
	defer tick.Stop()
	for {
		now := time.Now()
		if now.After(nextVersion) {
			nextVersion = now.Add(pollVersion)
			go e.checkVersions(ctx)
		}
		if now.After(nextDiscord) {
			nextDiscord = now.Add(pollDiscord)
			e.fromDiscord(ctx)
		}
		e.fromGame(ctx)
		select {
		case <-ctx.Done():
			return
		case <-tick.C:
		case <-e.wake:
			nextDiscord = time.Time{}
		}
	}
}

func (e *engine) checkVersions(ctx context.Context) {
	a, p := latest(ctx, releases)
	e.mu.Lock()
	defer e.mu.Unlock()
	if a != "" {
		e.st.AddonNew = a
	}
	if p != "" {
		e.st.AppNew = p
	}
}

func (e *engine) snapshot() (k *key, game, seen string, lines, sent []string) {
	e.mu.Lock()
	defer e.mu.Unlock()
	return e.key, e.save.Game, e.seen, e.lines, e.save.Sent
}

// fromDiscord brings the bot's lines to the game folder.
func (e *engine) fromDiscord(ctx context.Context) {
	k, game, seen, lines, _ := e.snapshot()
	if k == nil {
		return
	}
	got, id, err := e.dc.fetch(ctx, *k, seen)
	if got != nil {
		lines = got
	}
	var changed bool
	var fileErr error
	if err == nil {
		// Also when nothing is new: the folder may have been deleted, or the game's version changed.
		changed, fileErr = writeInbox(game, k.guild, lines)
	}
	e.mu.Lock()
	defer e.mu.Unlock()
	if e.key != k {
		return // the code was changed meanwhile
	}
	e.st.Error, e.st.GameError = text(err), text(fileErr)
	if err != nil {
		return
	}
	now := time.Now().Unix()
	e.st.Checked = now
	if fileErr == nil {
		e.seen, e.lines = id, lines
		if changed {
			e.st.Brought, e.st.BroughtN = now, len(lines)
		}
	}
}

// fromGame sends what the add-on left at the last logout or /reload: only the lines Discord does not have yet.
func (e *engine) fromGame(ctx context.Context) {
	k, game, _, _, sent := e.snapshot()
	if k == nil || game == "" || time.Now().Before(e.retry) {
		return
	}
	files := outFiles(game)
	fresh := false
	for p, t := range files {
		// (Wait 2 seconds after the game wrote it: the file is complete then.)
		if !e.known(p, t) && time.Since(t) > 2*time.Second {
			fresh = true
		}
	}
	if !fresh {
		return
	}
	all := []string{}
	for p := range files {
		b, err := os.ReadFile(p)
		if err != nil {
			return // the game is writing: next time
		}
		for _, l := range readOut(string(b), k.guild) {
			if !slices.Contains(all, l) {
				all = append(all, l)
			}
		}
	}
	news := []string{}
	for _, l := range all {
		if !slices.Contains(sent, l) && len(news) < maxLines {
			news = append(news, l)
		}
	}
	var err error
	if len(news) > 0 {
		err = e.dc.send(ctx, *k, news)
	}
	e.mu.Lock()
	defer e.mu.Unlock()
	if e.key != k {
		return
	}
	if err != nil {
		e.st.Error, e.retry = text(err), time.Now().Add(pollDiscord)
		return
	}
	for p, t := range files {
		if time.Since(t) > 2*time.Second {
			e.mtimes[p] = t
		}
	}
	if len(news) > 0 {
		e.st.Carried, e.st.CarriedN = time.Now().Unix(), len(news)
		// Remember what is still open; past events leave the list.
		keep := []string{}
		for _, l := range all {
			if slices.Contains(sent, l) || slices.Contains(news, l) {
				keep = append(keep, l)
			}
		}
		e.save.Sent = keep
		if err := e.save.store(e.dir); err != nil {
			e.st.Error = "Settings can't be saved: " + err.Error()
		}
	}
}

func (e *engine) known(p string, t time.Time) bool {
	e.mu.Lock()
	defer e.mu.Unlock()
	return e.mtimes[p].Equal(t)
}

func text(err error) string {
	if err == nil {
		return ""
	}
	return err.Error()
}
