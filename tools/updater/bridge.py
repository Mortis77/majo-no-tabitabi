"""Create the two small v1 migration archives and a public file inventory."""
from pathlib import Path
import hashlib
import json
import plistlib
import subprocess
import sys
import zipfile


def inventory(folder, target, suffix):
    path = folder / ("majo-" + target + ".zip")
    game = {}
    prefix = "MajoMigration/" + suffix
    with zipfile.ZipFile(path) as z:
        for i in z.infolist():
            if i.filename.startswith(prefix):
                name = i.filename[len(prefix):]
                if not name or name in game or ".." in name:
                    raise ValueError("Invalid migration inventory")
                game[name] = hashlib.sha256(z.read(i)).hexdigest()
    exe = "majo-client.exe" if target == "windows" else "Journey.app/Contents/MacOS/MajoUpdate"
    if exe not in game or not path.stat().st_size < 24 << 20:
        raise ValueError("Invalid migration archive")
    return {"bytes": path.stat().st_size, "sha256": hashlib.sha256(path.read_bytes()).hexdigest(), "game": game}


def build(work, folder):
    app = work / "Journey.app"
    contents = app / "Contents"
    binary = contents / "MacOS/MajoUpdate"
    binary.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(["lipo", "-create", str(work/"amd64"), str(work/"arm64"), "-output", str(binary)], check=True)
    (contents / "Info.plist").write_bytes(plistlib.dumps(dict(
        CFBundleIdentifier="io.github.shoalrat.majo-update", CFBundleName="Majo Update",
        CFBundleExecutable="MajoUpdate", CFBundleVersion="4", CFBundlePackageType="APPL", LSUIElement=True)))
    subprocess.run(["codesign", "--force", "--sign", "-", "--timestamp=none", str(app)], check=True)
    subprocess.run(["codesign", "--verify", "--strict", str(app)], check=True)
    goroot = Path(subprocess.check_output(["go", "env", "GOROOT"], text=True).strip())
    license = next(p/"LICENSE" for p in (goroot, goroot.parent) if (p/"LICENSE").is_file())
    for target in ("macos", "windows"):
        with zipfile.ZipFile(folder/("majo-"+target+".zip"), "w", zipfile.ZIP_DEFLATED) as z:
            z.write(license, "MajoMigration/GO-LICENSE.txt")
            z.write(Path(__file__).resolve().parents[2]/"LICENSE", "MajoMigration/LICENSE.txt")
            z.writestr("MajoMigration/README.txt",
                       "Automatic update for existing launchers only. Use the game website for full installers.\n")
            if target == "macos":
                for p in sorted(app.rglob("*")):
                    if p.is_file():
                        z.write(p, "MajoMigration/Majo.app/Contents/Helpers/"+p.relative_to(work).as_posix())
            else:
                z.write(work/"windows.exe", "MajoMigration/game/majo-client.exe")


if __name__ == "__main__":
    folder = Path(sys.argv[1])
    if len(sys.argv) > 2:
        build(Path(sys.argv[2]), folder)
    print(json.dumps({t: inventory(folder, t, prefix) for t, prefix in
                      [("windows", "game/"), ("macos", "Majo.app/Contents/Helpers/")]}))
