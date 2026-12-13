package main

import (
	"crypto/ed25519"
	"encoding/base64"
	"encoding/json"
	"os"
	"os/exec"
	"path/filepath"
	"runtime"
	"strings"
	"testing"
)

// Use the original release executable and a disposable OS profile. Stage
// the signed update offline to exercise the v1 -> helper -> game chain before
// switching the live feed. These launches use Godot's headless display driver.
func TestOriginalLauncher(t *testing.T) {
	old, zip := os.Getenv("MAJO_TEST_OLD_ENTRY"), os.Getenv("MAJO_TEST_MIGRATION")
	if old == "" || zip == "" {
		t.Skip("requires v1 release and migration archive")
	}
	if runtime.GOOS != "windows" && runtime.GOOS != "darwin" {
		t.Skip("desktop release")
	}
	profile := t.TempDir()
	base := filepath.Join(profile, "Library", "Application Support")
	if runtime.GOOS == "windows" {
		base = filepath.Join(profile, "local")
	}
	root := filepath.Join(base, "MajoJourney", "desktop-v1")
	save := filepath.Join(profile, "save")
	must(t, os.MkdirAll(root, 0700))
	must(t, os.MkdirAll(save, 0700))
	t.Setenv("HOME", profile)
	if runtime.GOOS == "windows" {
		t.Setenv("LOCALAPPDATA", base)
		must(t, os.MkdirAll(filepath.Join(profile, "roaming"), 0700))
		t.Setenv("APPDATA", filepath.Join(profile, "roaming"))
		t.Setenv("USERPROFILE", profile)
	}
	t.Setenv("MAJO_UPDATE_HOME", "")
	goRoot, e := os.UserConfigDir()
	if runtime.GOOS == "windows" {
		goRoot, e = os.UserCacheDir()
	}
	must(t, e)
	if goRoot != base {
		t.Fatal("unisolated user folders")
	}
	l := launcher{root: root, target: platform()}
	run := func(phase string) {
		t.Helper()
		log := filepath.Join(profile, phase+".log")
		cmd := exec.CommandContext(t.Context(), old, "--display-driver", "headless", "--audio-driver", "Dummy", "--log-file", log, "--", "--smoke="+phase, "--save-dir="+save)
		cmd.Dir = filepath.Dir(old)
		result, err := cmd.CombinedOutput()
		if err != nil {
			t.Fatalf("v1 %s: %v: %.370s", phase, err, result)
		}
		data, err := os.ReadFile(filepath.Join(save, "smoke-"+phase+".json"))
		must(t, err)
		var report struct{ OK bool }
		must(t, json.Unmarshal(data, &report))
		if !report.OK || !l.started() {
			t.Fatalf("v1 %s: no game or handshake", phase)
		}
	}
	must(t, os.WriteFile(l.file("disabled"), nil, 0600))
	run("new")
	raw, e := os.ReadFile("../../site/migration.json")
	must(t, e)
	sig, e := os.ReadFile("../../site/migration.sig")
	must(t, e)
	signature, e := base64.StdEncoding.DecodeString(strings.TrimSpace(string(sig)))
	must(t, e)
	if !ed25519.Verify(publicKey(), raw, signature) {
		t.Fatal("wrong helper signature")
	}
	data, e := json.Marshal(signedFeed{raw, signature})
	must(t, e)
	var r release
	must(t, json.Unmarshal(raw, &r))
	if r.Kind != "migration" || r.Serial != migrationSerial {
		t.Fatal("unexpected migration")
	}
	if _, err := check(data, publicKey(), l.target); err == nil {
		t.Fatal("v2 accepted v1 migration")
	}
	item := r.Files[l.target]
	if !matches(zip, item.SHA256) {
		t.Fatal("wrong helper")
	}
	output := l.version(migrationSerial)
	must(t, extract(t.Context(), zip, filepath.Join(output, "game"), l.target, item))
	must(t, os.WriteFile(filepath.Join(output, "manifest"), data, 0600))
	initial := state{Pending: migrationSerial}
	// Some players already installed an update with v1. Preserve its signed
	// inventory as the backup when v1 activates the migration.
	if path := os.Getenv("MAJO_TEST_PRIOR_FEED"); path != "" {
		feed, err := os.ReadFile(path)
		must(t, err)
		prior, err := check(feed, publicKey(), l.target)
		must(t, err)
		item := prior.Files[l.target]
		zip := os.Getenv("MAJO_TEST_PRIOR_ARCHIVE")
		if prior.Serial >= migrationSerial || !matches(zip, item.SHA256) {
			t.Fatal("wrong prior build")
		}
		dir := l.version(prior.Serial)
		must(t, extract(t.Context(), zip, filepath.Join(dir, "game"), l.target, item))
		must(t, os.WriteFile(filepath.Join(dir, "manifest"), feed, 0600))
		initial.Active = prior.Serial
	}
	must(t, l.save(initial))
	must(t, os.Remove(l.file("disabled")))
	run("load")
	if s := l.read(); s.Active != migrationSerial || s.Backup != initial.Active || s.Trying != 0 || s.Failed != 0 {
		t.Fatalf("did not confirm migration: %+v", s)
	}
	if _, e = os.Stat(l.file("v2/status")); e != nil {
		t.Fatal("missing v2 client", e)
	}
	must(t, os.WriteFile(l.file("disabled"), nil, 0600))
	must(t, os.Remove(filepath.Join(save, "smoke-load.json")))
	run("load")
	if l.read().Active != migrationSerial || !l.disabled() {
		t.Fatal("disabled player lost activation or setting")
	}
	t.Log("v1 original game, migration, continued save, disabled offline restart passed")
}
