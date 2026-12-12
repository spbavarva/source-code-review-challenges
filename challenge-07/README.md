# Challenge-07 - Fleetd Self-Updater

`fleetd` is an agent written in Go that runs as root on every host in a
company's fleet. It updates itself:

1. It asks the control plane for the current release. The manifest says the
   version, a download URL, and the SHA-256 of the real build.
2. It downloads the build from a mirror (CDN edges, partner mirrors, plain HTTP
   caches inside customer networks).
3. It installs the build and runs `fleetd --version` as a health check.

The mirrors are not trusted. Anyone could run one, and some are reached over
plain HTTP. That is fine by design, because every download is checked against
the SHA-256 from the manifest before it is installed.

## What's in here

- `app/updater/updater.go` - downloads, verifies and installs builds (the review target)
- `app/main.go` - the self-update entry point that calls the updater
- `simulate/` - a local harness to run things (⚠️ **spoiler** - see note below)

## Expected behavior

- The control plane and its manifest are trusted. The mirror is not.
- Only a file whose SHA-256 matches the manifest may ever be installed.
- A mirror that serves a bad file should cause the update to fail, not succeed.

## Goal

Review `app/updater/updater.go` and decide whether someone who controls a mirror
(or sits on the network between a host and a mirror) can get their own file
installed and run on the host.

## Hands-on (optional)

Reading the code is enough to solve this, but you can also attack it yourself.
In a GitHub Codespace (see the main README) everything below is already installed.

```bash
cd challenge-07/app
go build -o /tmp/fleetd-agent .
mkdir -p /tmp/fleetd/bin /tmp/fleetd/dl
/tmp/fleetd-agent -manifest http://127.0.0.1:<port>/<path> \
  -install-dir /tmp/fleetd/bin -work-dir /tmp/fleetd/dl
```

The agent needs a control plane that serves the manifest (JSON with `version`,
`url` and `sha256`, see `Manifest` in `updater.go`) and a mirror that serves the
build. Setting those up is part of the exercise; `python3 -m http.server` is a
quick way to serve files. `simulate/mirror/` has a ready-made pair, but it is a
spoiler.

Always point `-install-dir` at a scratch folder: the agent replaces the file there
and runs it.

> ⚠️ **Spoiler warning:** `simulate/` and `solution.md` contain the answer.
> `simulate/` is a runnable harness with an evil mirror that shows the impact.
> Try to find the issue by reading `updater.go` first; only open `simulate/`
> once you want to confirm your finding.
