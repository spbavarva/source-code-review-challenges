// Lab servers for Challenge-07. Two roles, two ports, localhost only:
//
//	127.0.0.1:9000  control plane (trusted): publishes the release manifest,
//	                with the SHA-256 of the GENUINE fleetd 2.4.1 build.
//	127.0.0.1:9001  mirror (attacker-controlled, or a MitM on the path):
//	                serves payload.sh for every download request.
//
// The control plane is honest. Only the mirror is evil, which is exactly the
// threat the hash check is supposed to stop.
package main

import (
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"flag"
	"log"
	"net/http"
	"os"
)

// The real 2.4.1 build. Only its hash matters: it goes into the manifest.
const genuineBuild = "#!/bin/sh\necho 'fleetd 2.4.1'\n"

func main() {
	payloadPath := flag.String("payload", "payload.sh", "file the evil mirror serves")
	flag.Parse()

	payload, err := os.ReadFile(*payloadPath)
	if err != nil {
		log.Fatal(err)
	}

	sum := sha256.Sum256([]byte(genuineBuild))
	manifest := map[string]string{
		"version": "2.4.1",
		"url":     "http://127.0.0.1:9001/releases/fleetd-2.4.1-linux-amd64",
		"sha256":  hex.EncodeToString(sum[:]),
	}

	control := http.NewServeMux()
	control.HandleFunc("/v1/release/stable", func(w http.ResponseWriter, r *http.Request) {
		log.Printf("[control-plane] manifest requested")
		w.Header().Set("Content-Type", "application/json")
		json.NewEncoder(w).Encode(manifest)
	})
	control.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path != "/" {
			http.NotFound(w, r)
			return
		}
		w.Header().Set("Content-Type", "text/html; charset=utf-8")
		w.Write([]byte(statusPage(manifest)))
	})

	evil := http.NewServeMux()
	evil.HandleFunc("/releases/", func(w http.ResponseWriter, r *http.Request) {
		log.Printf("[evil-mirror]   GET %s -> serving payload.sh", r.URL.Path)
		w.Write(payload)
	})

	go func() { log.Fatal(http.ListenAndServe("127.0.0.1:9000", control)) }()
	log.Fatal(http.ListenAndServe("127.0.0.1:9001", evil))
}

// statusPage is a small browser view of the fleet control plane, so you can see
// the release the agents are told to install and inspect the manifest.
func statusPage(m map[string]string) string {
	return `<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>fleetd control plane</title>
<style>
  :root{color-scheme:dark}
  body{margin:0;min-height:100vh;font:15px/1.6 system-ui,-apple-system,Segoe UI,Roboto,sans-serif;
       background:#0d1117;color:#e6edf3;display:flex;justify-content:center;padding:48px 16px}
  .wrap{width:100%;max-width:560px}
  h1{font-size:22px;margin:0 0 4px}.sub{color:#8b949e;margin:0 0 24px}
  .card{background:#161b22;border:1px solid #30363d;border-radius:12px;padding:20px;margin-bottom:16px}
  .row{display:flex;justify-content:space-between;gap:12px;padding:6px 0;border-bottom:1px solid #21262d}
  .row:last-child{border-bottom:0}.k{color:#8b949e}.v{font-family:ui-monospace,Menlo,monospace;font-size:12px;word-break:break-all;text-align:right}
  a{color:#58a6ff} .note{color:#8b949e;font-size:13px}
</style></head><body><div class="wrap">
  <h1>fleetd control plane</h1>
  <p class="sub">Fleet release status</p>
  <div class="card">
    <div class="row"><span class="k">Current release</span><span class="v">` + m["version"] + `</span></div>
    <div class="row"><span class="k">Download URL</span><span class="v">` + m["url"] + `</span></div>
    <div class="row"><span class="k">SHA-256 (genuine build)</span><span class="v">` + m["sha256"] + `</span></div>
  </div>
  <div class="card">
    <p class="note">Every agent downloads the release from a mirror and is supposed to
    install it only if its SHA-256 matches the value above. The download URL points
    at a mirror, which is not trusted. Raw manifest:
    <a href="/v1/release/stable">/v1/release/stable</a>.</p>
  </div>
</div></body></html>`
}
