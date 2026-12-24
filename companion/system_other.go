//go:build !windows

// Only for the tests and for working on the page: the app is for Windows.
package main

import (
	"fmt"
	"os"
)

const canAutorun = false

var stop = make(chan struct{})

func registryFolders() []string          { return []string{os.Getenv("NEST_GAME")} }
func autostart() bool                    { return false }
func setAutostart(bool) error            { return nil }
func refreshAutostart()                  {}
func protect(b []byte) ([]byte, error)   { return b, nil }
func unprotect(b []byte) ([]byte, error) { return b, nil }
func openWindow(address string)          { fmt.Println(address) }
func fail(msg string)                    { fmt.Fprintln(os.Stderr, msg) }
func runTray(func())                     { <-stop }
func quitTray()                          { close(stop) }
