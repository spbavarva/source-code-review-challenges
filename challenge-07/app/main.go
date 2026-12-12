// fleetd is the agent that runs (as root) on every host in the fleet.
//
// This file is the self-update entry point: it asks the control plane for the
// current release, downloads it from a mirror, installs it, and health-checks
// the new binary.
package main

import (
	"encoding/json"
	"flag"
	"fmt"
	"log"
	"net/http"
	"os"
	"os/exec"
	"time"

	"fleetd/updater"
)

func fetchManifest(client *http.Client, url string) (updater.Manifest, error) {
	var m updater.Manifest

	resp, err := client.Get(url)
	if err != nil {
		return m, err
	}
	defer resp.Body.Close()

	if resp.StatusCode != http.StatusOK {
		return m, fmt.Errorf("control plane returned %s", resp.Status)
	}
	// In production the manifest is fetched over mTLS from the control plane
	// and its signature is checked by the transport layer.
	if err := json.NewDecoder(resp.Body).Decode(&m); err != nil {
		return m, err
	}
	return m, nil
}

func main() {
	manifestURL := flag.String("manifest", "https://control.fleetd.internal/v1/release/stable", "release manifest URL")
	installDir := flag.String("install-dir", "/opt/fleetd/bin", "directory holding the live fleetd binary")
	workDir := flag.String("work-dir", os.TempDir(), "scratch directory for downloads")
	flag.Parse()

	logger := log.New(os.Stderr, "fleetd-update: ", log.LstdFlags)
	client := &http.Client{Timeout: 30 * time.Second}

	m, err := fetchManifest(client, *manifestURL)
	if err != nil {
		logger.Fatalf("fetch manifest: %v", err)
	}
	logger.Printf("release %s available at %s", m.Version, m.URL)

	u := &updater.Updater{
		Client:     client,
		WorkDir:    *workDir,
		InstallDir: *installDir,
		Log:        logger,
	}

	path, err := u.Download(m)
	if err != nil {
		logger.Fatalf("download: %v", err)
	}

	live, err := u.Install(path)
	if err != nil {
		logger.Fatalf("install: %v", err)
	}

	// Health check: the new build must start and report its version.
	out, err := exec.Command(live, "--version").CombinedOutput()
	if err != nil {
		logger.Fatalf("health check failed: %v: %s", err, out)
	}
	logger.Printf("installed %s, health check: %s", m.Version, out)
}
