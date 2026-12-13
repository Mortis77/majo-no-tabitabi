package main

import (
	"crypto/sha256"
	_ "embed"
	"encoding/hex"
	"encoding/json"
	"io"
	"io/fs"
	"maps"
	"os"
	"path/filepath"
	"runtime"
)

// These are the game inventories from the first three signed desktop releases.
// v1 knows only the fixed GitHub URL and will only install a signed game tree.
// The migration build is delivered through that normal path. It starts the
// existing signed game, and never modifies the original installation.
const migrationSerial = 4

//go:embed legacy.json
var oldGames []byte

type knownGame struct {
	Version        int
	Windows, MacOS map[string]string
}

func oldBundle(path, target string) (string, int, error) {
	// Only inspect the directory of the launcher that invoked this update.
	dir := filepath.Join(filepath.Dir(path), "game")
	if target == "macos" {
		dir = filepath.Join(filepath.Dir(path), "..", "Helpers")
	}
	exe, e := executable(dir, target)
	if e != nil {
		return "", 0, e
	}
	var games []knownGame
	if json.Unmarshal(oldGames, &games) != nil {
		return "", 0, invalid
	}
	seen := map[string]string{}
	err := filepath.WalkDir(dir, func(path string, d fs.DirEntry, err error) error {
		if err != nil {
			return err
		}
		if d.IsDir() {
			return nil
		}
		if !d.Type().IsRegular() {
			return invalid
		}
		name, e := filepath.Rel(dir, path)
		if e != nil {
			return e
		}
		f, e := os.Open(path)
		if e != nil {
			return e
		}
		defer f.Close()
		h := sha256.New()
		if _, e = io.Copy(h, f); e != nil {
			return e
		}
		seen[filepath.ToSlash(name)] = hex.EncodeToString(h.Sum(nil))
		return nil
	})
	if err != nil {
		return "", 0, err
	}
	for _, game := range games {
		files := game.Windows
		if target == "macos" {
			files = game.MacOS
		}
		if maps.Equal(seen, files) {
			return exe, game.Version, nil
		}
	}
	return "", 0, invalid
}

func previous(root, target string, parent func() (string, error)) (string, int, error) {
	var s state
	data, e := os.ReadFile(filepath.Join(root, "state.json"))
	if e != nil || json.Unmarshal(data, &s) != nil {
		return "", 0, invalid
	}
	var n int
	switch {
	case s.Trying == migrationSerial:
		n = s.Active
	case s.Active == migrationSerial:
		n = s.Backup
	default:
		return "", 0, invalid
	}
	if n < 0 || n >= migrationSerial {
		return "", 0, invalid
	}
	if n > 0 {
		// While v1 is trying the migration the old build is active. Afterwards
		// it remains the v1 backup. Revalidate it with the original public key.
		old := launcher{root: root, target: target, key: publicKey()}
		exe, err := old.installed(n)
		return exe, n, err
	}
	path, e := parent()
	if e != nil || !filepath.IsAbs(path) {
		return "", 0, invalid
	}
	return oldBundle(path, target)
}

func migrate(args []string) int {
	base, e := os.UserConfigDir()
	if runtime.GOOS == "windows" {
		base, e = os.UserCacheDir()
	}
	if e != nil {
		return 1
	}
	root := filepath.Join(base, "MajoJourney", "desktop-v1")
	// A v1 launch already holds the installation lock. This is not a second
	// user-facing entry point. Never run it in place of another installation.
	if os.Getenv("MAJO_UPDATE_HOME") != root {
		return 1
	}
	current, e := os.Executable()
	if e != nil {
		return 1
	}
	expected, e := executable(filepath.Join(root, "build-4", "game"), platform())
	if e != nil {
		return 1
	}
	a, ea := os.Stat(current)
	b, eb := os.Stat(expected)
	if ea != nil || eb != nil || !os.SameFile(a, b) {
		return 1
	}
	exe, n, e := previous(root, platform(), parentLauncher)
	if e != nil {
		return 1
	} // v1's failed-start path restores the known-good game.
	// Build 4 repackages the exact build 3 game; only the outer launcher
	// changed. The signing tool checks this invariant on the migration release.
	if n == 3 {
		n = 4
	}
	dir := filepath.Join(root, "v2")
	if os.MkdirAll(dir, 0700) != nil {
		return 1
	}
	l := launcher{dir, exe, platform(), n, publicKey(), httpClient()}
	return l.launch(args)
}
