# Challenge-07 - Fleetd Self-Updater

**Difficulty:** intermediate | **Language:** Go | **Bug class:** integrity check skipped on the retry path

`fleetd` is an agent written in Go that runs as root on every host in a company's
fleet. It updates itself:

1. It asks the control plane for the current release. The manifest says the
   version, a download URL, and the SHA-256 of the real build.
2. It downloads the build from a mirror (CDN edges, partner mirrors, plain HTTP
   caches inside customer networks).
3. It installs the build and runs `fleetd --version` as a health check.

The mirrors are not trusted. Anyone could run one, and some are reached over plain
HTTP. That is meant to be fine, because every download is checked against the
SHA-256 from the manifest before it is installed.

## Your mission

Play the mirror (or a MitM on the network path). Get your own build installed and
run on the host, and capture the flag:

```
FLAG{...}
```

The agent holds the fleet enrollment secret in its environment. Code that runs as
the agent can read it. That is the flag.

## Run it

In a GitHub Codespace (see the main README), or locally with Go. First, look at
the lab from the control plane's side:

```bash
cd challenge-07
go run simulate/mirror/main.go -payload simulate/payload.sh
```

This starts the honest control plane on port 9000 and the evil mirror on 9001.
In Codespaces, open port 9000 from the **Ports** tab to see the fleet status page
and the release manifest the agents are told to install. (Stop it with Ctrl-C when
you have looked around; `simulate/run.sh` starts its own copy.)

## What to review

The bug is in **`app/updater/updater.go`** (how a build is downloaded, verified,
and installed). `app/main.go` is just the entry point.

## How the attack works

You do not hand-craft a payload here. The exploit is about the logic: the agent
checks the hash on the first download, but the evil mirror makes that first check
fail, and you need to find what happens next.

The build your mirror serves is `simulate/payload.sh`. That is the one file you
control. Open it and look at the command it runs as the agent; it is already set
to leak the secret. Then run one full update:

```bash
bash challenge-07/simulate/run.sh
```

The harness starts the servers, runs one self-update against the evil mirror, and
prints what got installed and what leaked.

## Hints

Open these one at a time, only if you are stuck.

<details><summary>Hint 1 - where to look</summary>

A mismatched hash makes `Download` call `retry`. Read `retry` carefully and
compare it to the first attempt in `Download`. What does the first attempt do
that `retry` does not?
</details>

<details><summary>Hint 2 - what is wrong</summary>

`Download` verifies the SHA-256, and on a mismatch it calls `retry`. But `retry`
just re-fetches the file and returns it. It never calls `verifySHA256`. So a
mirror that always serves a bad file fails the first check, then gets its file
installed unverified on the retry.
</details>

<details><summary>Hint 3 - how to exploit</summary>

The evil mirror serves `payload.sh` every time. The first download fails the hash
check, the retry installs it without checking, and the health check runs it as
the agent. The payload leaks `$FLAG` to `/tmp/fleetd-loot.txt`. Run
`simulate/run.sh` and read that file (or the flag line it prints).
</details>

## Check your flag

```bash
./simulate/check-flag.sh 'FLAG{...}'
```

## Confirm or compare your answer

`simulate/run.sh` runs the whole attack, and `solution.md` explains the root cause
and the fix. Both are spoilers; try to find the bug in `updater.go` first.

## Real world

Skipping the integrity check on a retry or error path is a real pattern:

- **APT retry downgrade (2026):** a flaw in how Debian/Ubuntu's APT handled
  retries let a network attacker serve unverified content on the retry path, the
  same "first check fails, retry is trusted" shape as this challenge.
- **CVE-2019-3462 - APT:** a content-injection flaw let a MitM or malicious mirror
  get arbitrary code run as root during package installs.

The fix is the same in all of them: verify the artifact on **every** path that can
install it, including retries and fallbacks. There is no "download again without
checking" that is ever safe.
