package main

import (
	"encoding/json"
	"os"
	"path/filepath"
)

// saved is what the app remembers, in %AppData%\AngryOwlNestApp\settings.json.
type saved struct {
	Game string   `json:"game"`
	Code []byte   `json:"code"` // encrypted by Windows for this user (DPAPI)
	Sent []string `json:"sent"` // the game's lines Discord already has
}

func configDir() (string, error) {
	base, err := os.UserConfigDir()
	if err != nil {
		return "", err
	}
	dir := filepath.Join(base, "AngryOwlNestApp")
	return dir, os.MkdirAll(dir, 0o700)
}

func loadSaved(dir string) (s saved) {
	if b, err := os.ReadFile(filepath.Join(dir, "settings.json")); err == nil {
		_ = json.Unmarshal(b, &s)
	}
	return s
}

func (s saved) store(dir string) error {
	b, err := json.Marshal(s)
	if err != nil {
		return err
	}
	path := filepath.Join(dir, "settings.json")
	if err := os.WriteFile(path+".new", b, 0o600); err != nil {
		return err
	}
	return os.Rename(path+".new", path)
}
