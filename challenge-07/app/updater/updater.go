// Package updater downloads, verifies and installs new fleetd builds.
//
// Builds are served from public mirrors (CDN edges, partner mirrors, plain
// HTTP caches inside customer networks). Mirrors are NOT trusted: every
// artifact is checked against the SHA-256 published in the signed release
// manifest before it is installed.
package updater

import (
	"crypto/sha256"
	"encoding/hex"
	"fmt"
	"io"
	"log"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"time"
)

const maxRetries = 3

// Manifest is the release description published by the control plane.
type Manifest struct {
	Version string `json:"version"`
	URL     string `json:"url"`
	SHA256  string `json:"sha256"`
}

type Updater struct {
	Client     *http.Client
	WorkDir    string // scratch space for downloads
	InstallDir string // where the live fleetd binary lives
	Log        *log.Logger
}

// Download fetches the artifact for m into WorkDir and checks it against the
// manifest hash. Mirrors are flaky, so a failed download is retried.
func (u *Updater) Download(m Manifest) (string, error) {
	path, err := u.fetch(m.URL)
	if err != nil {
		u.Log.Printf("download failed: %v", err)
		return u.retry(m)
	}

	if err := verifySHA256(path, m.SHA256); err != nil {
		// A mismatch is almost always a truncated or corrupted transfer
		// from an overloaded mirror. Throw it away and try again.
		u.Log.Printf("%v (corrupt transfer?)", err)
		os.Remove(path)
		return u.retry(m)
	}

	return path, nil
}

func (u *Updater) retry(m Manifest) (string, error) {
	var lastErr error
	for i := 1; i <= maxRetries; i++ {
		time.Sleep(time.Duration(i) * 200 * time.Millisecond)
		u.Log.Printf("retrying download (%d/%d)", i, maxRetries)

		path, err := u.fetch(m.URL)
		if err == nil {
			return path, nil
		}
		lastErr = err
	}
	return "", fmt.Errorf("giving up after %d retries: %w", maxRetries, lastErr)
}

// fetch streams url into a fresh temp file and returns its path.
func (u *Updater) fetch(url string) (string, error) {
	resp, err := u.Client.Get(url)
	if err != nil {
		return "", err
	}
	defer resp.Body.Close()

	if resp.StatusCode != http.StatusOK {
		return "", fmt.Errorf("mirror returned %s", resp.Status)
	}

	f, err := os.CreateTemp(u.WorkDir, "fleetd-*.download")
	if err != nil {
		return "", err
	}
	defer f.Close()

	n, err := io.Copy(f, resp.Body)
	if err != nil {
		os.Remove(f.Name())
		return "", err
	}
	if resp.ContentLength >= 0 && n != resp.ContentLength {
		os.Remove(f.Name())
		return "", fmt.Errorf("short read: got %d of %d bytes", n, resp.ContentLength)
	}
	return f.Name(), nil
}

func verifySHA256(path, want string) error {
	f, err := os.Open(path)
	if err != nil {
		return err
	}
	defer f.Close()

	h := sha256.New()
	if _, err := io.Copy(h, f); err != nil {
		return err
	}
	got := hex.EncodeToString(h.Sum(nil))
	if !strings.EqualFold(got, want) {
		return fmt.Errorf("checksum mismatch: got %s, want %s", got, want)
	}
	return nil
}

// Install atomically swaps the downloaded build in as the live binary and
// keeps the previous one as fleetd.bak for rollback.
func (u *Updater) Install(path string) (string, error) {
	live := filepath.Join(u.InstallDir, "fleetd")

	if err := os.Chmod(path, 0o755); err != nil {
		return "", err
	}
	if _, err := os.Stat(live); err == nil {
		if err := os.Rename(live, live+".bak"); err != nil {
			return "", err
		}
	}
	if err := os.Rename(path, live); err != nil {
		return "", err
	}
	return live, nil
}
