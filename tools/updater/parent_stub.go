//go:build !windows && (!darwin || !cgo)

package main

func parentLauncher() (string, error) { return "", invalid }
