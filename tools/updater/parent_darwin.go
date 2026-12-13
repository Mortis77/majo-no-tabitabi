//go:build darwin && cgo

package main

/*
#include <libproc.h>
#include <unistd.h>
static int launcherPath(char *buf, int size) {
    return proc_pidpath(getppid(), buf, size);
}
*/
import "C"
import "unsafe"

func parentLauncher() (string, error) {
	var p [C.PROC_PIDPATHINFO_MAXSIZE]byte
	n := C.launcherPath((*C.char)(unsafe.Pointer(&p[0])), C.int(len(p)))
	if n <= 0 || int(n) >= len(p) {
		return "", invalid
	}
	return C.GoString((*C.char)(unsafe.Pointer(&p[0]))), nil
}
