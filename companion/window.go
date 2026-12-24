package main

import (
	"context"
	"crypto/rand"
	"crypto/subtle"
	"embed"
	"encoding/hex"
	"encoding/json"
	"io/fs"
	"net"
	"net/http"
	"time"
)

//go:embed web
var webFiles embed.FS

// window serves the app's one page, to this PC only: 127.0.0.1, a random port, and a secret in the
// address. Other sites open in the browser can neither read it nor click in it.
type window struct {
	address string // http://127.0.0.1:port/secret/
	server  *http.Server
}

func newWindow(e *engine, show, quit func()) (*window, error) {
	ln, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		return nil, err
	}
	b := make([]byte, 24)
	if _, err := rand.Read(b); err != nil {
		return nil, err
	}
	secret, host := hex.EncodeToString(b), ln.Addr().String()
	base := "/" + secret + "/"

	web, _ := fs.Sub(webFiles, "web")
	mux := http.NewServeMux()
	mux.Handle("GET "+base, http.StripPrefix(base, http.FileServerFS(web)))
	mux.HandleFunc("GET "+base+"status", func(w http.ResponseWriter, _ *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		_ = json.NewEncoder(w).Encode(e.status())
	})
	mux.HandleFunc("POST "+base+"save", func(w http.ResponseWriter, r *http.Request) {
		var in struct {
			Game, Code string
			Autostart  bool
		}
		if json.NewDecoder(http.MaxBytesReader(w, r.Body, 4096)).Decode(&in) != nil {
			http.Error(w, "bad request", http.StatusBadRequest)
			return
		}
		ctx, cancel := context.WithTimeout(r.Context(), 30*time.Second)
		defer cancel()
		if err := e.set(ctx, in.Game, in.Code, in.Autostart); err != nil {
			http.Error(w, err.Error(), http.StatusUnprocessableEntity)
			return
		}
		w.WriteHeader(http.StatusNoContent)
	})
	mux.HandleFunc("POST "+base+"show", func(w http.ResponseWriter, _ *http.Request) { show(); w.WriteHeader(http.StatusNoContent) })
	mux.HandleFunc("POST "+base+"quit", func(w http.ResponseWriter, _ *http.Request) {
		w.WriteHeader(http.StatusNoContent)
		go func() { time.Sleep(200 * time.Millisecond); quit() }()
	})

	guard := http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		h := w.Header()
		h.Set("Content-Security-Policy", "default-src 'none'; style-src 'self'; script-src 'self'; img-src 'self'; connect-src 'self'; frame-ancestors 'none'; form-action 'none'; base-uri 'none'")
		h.Set("X-Content-Type-Options", "nosniff")
		h.Set("Referrer-Policy", "no-referrer")
		h.Set("Cache-Control", "no-store")
		origin := r.Header.Get("Origin")
		good := len(r.URL.Path) >= len(base) && subtle.ConstantTimeCompare([]byte(r.URL.Path[:len(base)]), []byte(base)) == 1
		if !good || r.Host != host || (origin != "" && origin != "http://"+host) {
			http.NotFound(w, r)
			return
		}
		mux.ServeHTTP(w, r)
	})
	win := &window{address: "http://" + host + base, server: &http.Server{Handler: guard, ReadHeaderTimeout: 5 * time.Second}}
	go func() { _ = win.server.Serve(ln) }()
	return win, nil
}
