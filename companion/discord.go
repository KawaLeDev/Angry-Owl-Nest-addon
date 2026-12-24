package main

import (
	"bytes"
	"context"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"mime/multipart"
	"net/http"
	"net/url"
	"regexp"
	"strings"
	"time"
	"unicode/utf8"
)

// key opens one mailbox of the guild's bot, in one private Discord channel, and nothing else.
type key struct{ hook, token, message, guild string }

var (
	codeShape = regexp.MustCompile(`^NEST1\.(\d{15,22})\.([A-Za-z0-9_-]{20,120})\.(\d{15,22})\.([A-Za-z0-9_-]{2,200})$`)

	errRevoked = errors.New("This code no longer works. Type /app connect on Discord to get a new one.")
	errBadCode = errors.New("This is not a full code. On Discord, type /app connect and copy the whole line.")
	errOffline = errors.New("Discord can't be reached. I try again by myself.")
)

func parseCode(s string) (key, error) {
	m := codeShape.FindStringSubmatch(strings.Trim(strings.TrimSpace(s), "`"))
	if m == nil {
		return key{}, errBadCode
	}
	g, err := base64.RawURLEncoding.DecodeString(m[4])
	if err != nil || !utf8.Valid(g) || strings.ContainsAny(string(g), "\r\n") {
		return key{}, errBadCode
	}
	return key{m[1], m[2], m[3], string(g)}, nil
}

type discord struct {
	api    string // https://discord.com/api/v10
	files  string // the only host files are taken from
	client *http.Client
}

func newDiscord() *discord {
	return &discord{
		api: "https://discord.com/api/v10", files: "https://cdn.discordapp.com/",
		client: &http.Client{
			Timeout:       20 * time.Second,
			CheckRedirect: func(*http.Request, []*http.Request) error { return errors.New("redirect refused") },
		},
	}
}

// do hides the address in errors: it holds the key.
func (d *discord) do(ctx context.Context, method, address, contentType string, body io.Reader) ([]byte, error) {
	req, err := http.NewRequestWithContext(ctx, method, address, body)
	if err != nil {
		return nil, errors.New("bad request")
	}
	req.Header.Set("User-Agent", "DiscordBot (https://github.com/KawaLeDev/Angry-Owl-Nest-addon, "+version+")")
	if contentType != "" {
		req.Header.Set("Content-Type", contentType)
	}
	res, err := d.client.Do(req)
	if err != nil {
		return nil, errOffline
	}
	defer res.Body.Close()
	b, err := io.ReadAll(io.LimitReader(res.Body, maxFile+1))
	switch {
	case res.StatusCode == 401 || res.StatusCode == 403 || res.StatusCode == 404:
		return nil, errRevoked
	case res.StatusCode >= 300:
		return nil, fmt.Errorf("Discord answered %d. I try again by myself.", res.StatusCode)
	case err != nil:
		return nil, errOffline
	case len(b) > maxFile:
		return nil, errors.New("The file from Discord is too big.")
	}
	return b, nil
}

// fetch reads the mailbox. seen = the file we already have: then nothing is downloaded and lines is nil.
func (d *discord) fetch(ctx context.Context, k key, seen string) (lines []string, id string, err error) {
	b, err := d.do(ctx, "GET", d.api+"/webhooks/"+k.hook+"/"+k.token+"/messages/"+k.message, "", nil)
	if err != nil {
		return nil, seen, err
	}
	var m struct {
		Attachments []struct{ ID, Filename, URL string }
	}
	if json.Unmarshal(b, &m) != nil {
		return nil, seen, errOffline
	}
	for _, a := range m.Attachments {
		if a.Filename != "discord.txt" {
			continue
		}
		if a.ID == seen {
			return nil, seen, nil
		}
		if u, err := url.Parse(a.URL); err != nil || !strings.HasPrefix(u.String(), d.files) {
			return nil, seen, errors.New("The file is not on Discord: refused.")
		}
		text, err := d.do(ctx, "GET", a.URL, "", nil)
		if err != nil {
			return nil, seen, errOffline // the mailbox itself answered: the key is good
		}
		lines, ok := parseFile(string(text))
		if !ok {
			return nil, seen, errors.New("The bot speaks a newer format. Update this app.")
		}
		return lines, a.ID, nil
	}
	return nil, seen, errors.New("The mailbox on Discord is empty. Type /app connect there to get a new code.")
}

// send posts what the game knows. The bot reads the file, then deletes it.
func (d *discord) send(ctx context.Context, k key, lines []string) error {
	var buf bytes.Buffer
	w := multipart.NewWriter(&buf)
	// 4096 = no notification for the officers who see the channel.
	_ = w.WriteField("payload_json", `{"content":"From the game","flags":4096,"allowed_mentions":{"parse":[]}}`)
	f, _ := w.CreateFormFile("files[0]", "game.txt")
	_, _ = io.WriteString(f, header+"\n"+strings.Join(lines, "\n")+"\n")
	_ = w.Close()
	_, err := d.do(ctx, "POST", d.api+"/webhooks/"+k.hook+"/"+k.token+"?wait=true", w.FormDataContentType(), &buf)
	return err
}

// latest reads the newest published versions of the add-on and of this app, from the public GitHub page.
func latest(ctx context.Context, address string) (addonV, appV string) {
	req, err := http.NewRequestWithContext(ctx, "GET", address, nil)
	if err != nil {
		return
	}
	req.Header.Set("User-Agent", "AngryOwlNestApp/"+version)
	res, err := (&http.Client{Timeout: 20 * time.Second}).Do(req)
	if err != nil {
		return
	}
	defer res.Body.Close()
	var list []struct {
		Tag        string `json:"tag_name"`
		Draft      bool
		Prerelease bool
	}
	if res.StatusCode != 200 || json.NewDecoder(io.LimitReader(res.Body, 4<<20)).Decode(&list) != nil {
		return
	}
	shape := regexp.MustCompile(`^(app-)?v(\d+\.\d+\.\d+)$`)
	for _, r := range list {
		m := shape.FindStringSubmatch(r.Tag)
		if m == nil || r.Draft || r.Prerelease {
			continue
		}
		p := &addonV
		if m[1] != "" {
			p = &appV
		}
		if *p == "" || newer(*p, m[2]) {
			*p = m[2]
		}
	}
	return
}
