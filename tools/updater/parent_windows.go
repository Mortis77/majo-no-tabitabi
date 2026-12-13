package main

import (
	"os"
	"syscall"
	"unsafe"
)

func parentLauncher() (string, error) {
	const queryLimitedInformation = 0x1000
	h, err := syscall.OpenProcess(queryLimitedInformation, false, uint32(os.Getppid()))
	if err != nil {
		return "", err
	}
	defer syscall.CloseHandle(h)
	p := make([]uint16, 32768)
	length := uint32(len(p))
	query := syscall.NewLazyDLL("kernel32.dll").NewProc("QueryFullProcessImageNameW")
	if ok, _, e := query.Call(uintptr(h), 0, uintptr(unsafe.Pointer(&p[0])), uintptr(unsafe.Pointer(&length))); ok == 0 {
		return "", e
	}
	return syscall.UTF16ToString(p[:length]), nil
}
