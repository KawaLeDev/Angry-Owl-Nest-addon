#!/bin/sh
# Builds AngryOwlNestApp.exe (works on Linux, macOS and Windows with Git Bash). Needs Go.
set -e
cd "$(dirname "$0")"
V=$(cat VERSION)
go run github.com/tc-hib/go-winres@v0.3.3 make --arch amd64 --product-version "$V" --file-version "$V"
CGO_ENABLED=0 GOOS=windows GOARCH=amd64 go build -trimpath -ldflags "-s -w -H windowsgui -X main.version=$V" -o AngryOwlNestApp.exe .
rm -f rsrc_windows_*.syso
