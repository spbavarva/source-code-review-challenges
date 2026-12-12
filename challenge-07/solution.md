# Challenge-07 - Solution

The updater checks the hash of the first download only. If that check fails, it
downloads the file again and returns the new copy without checking it. So an
evil mirror just serves its own file twice: the first copy is rejected, the
second is installed and run as root. This is the same idea as the 2026
Debian/Ubuntu APT flaw, where a man-in-the-middle used APT's download retry to
swap a verified package for a malicious one and run code as root.

## The bug - the retry path skips verification

In `app/updater/updater.go`, `Download` does the right thing on the first try:

```go
if err := verifySHA256(path, m.SHA256); err != nil {
    u.Log.Printf("%v (corrupt transfer?)", err)
    os.Remove(path)
    return u.retry(m)
}
```

But on a mismatch it hands off to `retry`, which only fetches:

```go
path, err := u.fetch(m.URL)
if err == nil {
    return path, nil   // never verified
}
```

The comment shows the wrong assumption: a hash mismatch is treated as a flaky
network, not as a possible attack. Yet a mismatch is exactly what an attack
looks like, and it sends the code down the one path with no check.

The rest of the file looks careful (status check, short-read check, atomic
install, backup), which makes the missing check easy to miss.

## The attack

1. The control plane publishes the real hash. The attacker cannot change it.
2. The attacker controls the mirror, or intercepts plain HTTP to it.
3. Every download request gets the attacker's file.
4. Try 1: hash mismatch, rejected. Retry: no hash check, accepted.
5. `main.go` installs it and runs `fleetd --version`, which runs the attacker's
   file as root.

`simulate/payload.sh` is the attacker's "update". It writes `id` to
`/tmp/pwned.txt` and prints `fleetd 2.4.1` so the health check passes.

## Proof of concept

```bash
bash challenge-07/simulate/run.sh
```

You will see the checksum mismatch, one retry, `installed 2.4.1`, the contents of
`/tmp/pwned.txt`, and the flag leaked from the agent's environment. The payload
(`simulate/payload.sh`) runs as the agent during the health check, which is how it
reads `$FLAG`.

## The fix

1. **Verify every download, not just the first.** Put the hash check inside one
   function that fetches and verifies, and use it for the first try and every
   retry:

   ```go
   func (u *Updater) fetchVerified(m Manifest) (string, error) {
       path, err := u.fetch(m.URL)
       if err != nil {
           return "", err
       }
       if err := verifySHA256(path, m.SHA256); err != nil {
           os.Remove(path)
           return "", err
       }
       return path, nil
   }
   ```

2. **Verify right before installing.** `Install` should refuse any file whose
   hash does not match, so no code path can skip it.
3. **Treat a mismatch as a security event.** Log it loudly and stop, or retry
   from a different mirror, but never accept an unchecked file.
4. **Use HTTPS to mirrors** where possible, and sign the builds themselves so a
   hash bug is not the only defense.

## References

- 0day.digest, "Debian and Ubuntu APT Flaw Lets MitM Attackers Run Code as
  Root" (Nov 2026):
  https://spbavarva.github.io/0day.digest/posts/debian-ubuntu-apt-mitm-root-rce/
- CVE-2019-3462 - earlier APT flaw where a MitM injected content during download
  and got code execution as root: https://justi.cz/security/2019/01/22/apt-rce.html
- CWE-494: Download of Code Without Integrity Check:
  https://cwe.mitre.org/data/definitions/494.html
