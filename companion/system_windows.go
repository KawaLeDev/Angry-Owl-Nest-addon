package main

import (
	_ "embed"
	"errors"
	"os"
	"os/exec"
	"path/filepath"
	"unsafe"

	"fyne.io/systray"
	"golang.org/x/sys/windows"
	"golang.org/x/sys/windows/registry"
)

//go:embed app.ico
var icon []byte

const (
	canAutorun = true
	runKey     = `Software\Microsoft\Windows\CurrentVersion\Run`
	runName    = "AngryOwlNestApp"
)

func registryFolders() (out []string) {
	for _, p := range []string{`SOFTWARE\WOW6432Node\Blizzard Entertainment\World of Warcraft`, `SOFTWARE\Blizzard Entertainment\World of Warcraft`} {
		k, err := registry.OpenKey(registry.LOCAL_MACHINE, p, registry.QUERY_VALUE)
		if err != nil {
			continue
		}
		if s, _, err := k.GetStringValue("InstallPath"); err == nil {
			out = append(out, s)
		}
		k.Close()
	}
	return out
}

func runCommand() (string, error) {
	exe, err := os.Executable()
	return `"` + exe + `" --quiet`, err
}

func autostart() bool {
	k, err := registry.OpenKey(registry.CURRENT_USER, runKey, registry.QUERY_VALUE)
	if err != nil {
		return false
	}
	defer k.Close()
	_, _, err = k.GetStringValue(runName)
	return err == nil
}

func setAutostart(on bool) error {
	k, _, err := registry.CreateKey(registry.CURRENT_USER, runKey, registry.SET_VALUE)
	if err != nil {
		return err
	}
	defer k.Close()
	if !on {
		if err := k.DeleteValue(runName); err != nil && !errors.Is(err, registry.ErrNotExist) {
			return err
		}
		return nil
	}
	cmd, err := runCommand()
	if err != nil {
		return err
	}
	return k.SetStringValue(runName, cmd)
}

// refreshAutostart: the file was moved or replaced by a newer one, Windows must start that one.
func refreshAutostart() {
	if autostart() {
		_ = setAutostart(true)
	}
}

// protect and unprotect: Windows encrypts for this user on this PC (DPAPI).
func protect(b []byte) ([]byte, error) {
	var out windows.DataBlob
	if err := windows.CryptProtectData(blob(b), nil, nil, 0, nil, windows.CRYPTPROTECT_UI_FORBIDDEN, &out); err != nil {
		return nil, err
	}
	return take(out), nil
}

func unprotect(b []byte) ([]byte, error) {
	if len(b) == 0 {
		return nil, errors.New("empty")
	}
	var out windows.DataBlob
	if err := windows.CryptUnprotectData(blob(b), nil, nil, 0, nil, windows.CRYPTPROTECT_UI_FORBIDDEN, &out); err != nil {
		return nil, err
	}
	return take(out), nil
}

func blob(b []byte) *windows.DataBlob { return &windows.DataBlob{Size: uint32(len(b)), Data: &b[0]} }

func take(d windows.DataBlob) []byte {
	defer windows.LocalFree(windows.Handle(unsafe.Pointer(d.Data)))
	return append([]byte(nil), unsafe.Slice(d.Data, d.Size)...)
}

// openWindow: Edge (part of Windows) shows the page as a plain window; else the usual browser.
func openWindow(address string) {
	for _, v := range []string{"ProgramFiles(x86)", "ProgramFiles"} {
		edge := filepath.Join(os.Getenv(v), `Microsoft\Edge\Application\msedge.exe`)
		if _, err := os.Stat(edge); err == nil && exec.Command(edge, "--app="+address, "--window-size=560,820").Start() == nil {
			return
		}
	}
	a, _ := windows.UTF16PtrFromString(address)
	open, _ := windows.UTF16PtrFromString("open")
	_ = windows.ShellExecute(0, open, a, nil, nil, windows.SW_SHOWNORMAL)
}

func fail(msg string) {
	m, _ := windows.UTF16PtrFromString(msg)
	t, _ := windows.UTF16PtrFromString("Angry Owl Nest")
	_, _ = windows.MessageBox(0, m, t, windows.MB_OK|windows.MB_ICONERROR)
}

// runTray shows the owl next to the clock until Quit.
func runTray(show func()) {
	systray.Run(func() {
		systray.SetIcon(icon)
		systray.SetTooltip("Angry Owl Nest")
		systray.SetOnTapped(show)
		open := systray.AddMenuItem("Open", "")
		quit := systray.AddMenuItem("Quit", "")
		go func() {
			for {
				select {
				case <-open.ClickedCh:
					show()
				case <-quit.ClickedCh:
					systray.Quit()
					return
				}
			}
		}()
	}, nil)
}

func quitTray() { systray.Quit() }
