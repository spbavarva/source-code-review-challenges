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

	evil := http.NewServeMux()
	evil.HandleFunc("/releases/", func(w http.ResponseWriter, r *http.Request) {
		log.Printf("[evil-mirror]   GET %s -> serving payload.sh", r.URL.Path)
		w.Write(payload)
	})

	go func() { log.Fatal(http.ListenAndServe("127.0.0.1:9000", control)) }()
	log.Fatal(http.ListenAndServe("127.0.0.1:9001", evil))
}
