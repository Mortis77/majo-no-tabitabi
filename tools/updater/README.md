# Desktop channel

The signed feed at [client-update-v2.json](https://weikezhang.cn/majo-no-tabitabi/client-update-v2.json) and the download buttons are generated from the same release. Merging ordinary code never deploys an untested client to players. Publishing a newer signed build number activates delivery after Pages deployment. The website stays on its own piece cache.

## What the player keeps

Players on 0.1.0 or earlier must download one new package. Extract the entire archive into a fresh directory. Launch the top-level `majo-client.exe` or `Majo.app`. A shortcut to the inner game bypasses the updater. Both packages include a working copy of the game. The launcher is a small static executable built from the Go standard library. There is no installer service or administrator requirement. The original application and Godot save folder stay in place.

Only the desktop launcher sets `MAJO_UPDATE_HOME`. The title reports startup success once the world is ready. The launcher then checks the HTTPS channel once per launch, including when the player has already started playing. A switch in Settings writes a separate `disabled` marker. Switching off cancels network work and pauses pending activation. Re-enabling resumes checks. A successful download is used on the next launch. The launcher neither closes a playing session nor creates a background service. The window can close at any point.

## Delivery and migration

The launcher checks the site first. If it cannot retrieve a valid signed feed, it tries the same raw manifest and signature on GitHub main. A signed SHA-256 selects `updates/<digest>.json` on the site. The launcher reuses matching bytes in the installed game and downloads missing pieces with up to six workers. PCK data shares the Web chunk boundaries. Engine files use fixed blocks. Interrupted transfers keep verified pieces. A missing or invalid plan, a stalled transfer or a failed verification falls back to the signed release's full GitHub archive with HTTP Range resume. Allow around 3 GB free space.

The store is `MajoJourney/desktop-v1` under macOS Application Support or Windows LocalAppData. Both entry paths share the launch lock, disabled switch and startup confirmation. The new launcher keeps its own state, staged builds, cache and previous build under `v2`. Original app files and the Godot save folder stay in place.

Keep `client-update.json` pinned to the signed build 4 migration in `site/migration.json` and `site/migration.sig`. The original 0.2.0 through 0.3.1 launchers can only fetch signed GitHub archives. They download this component once using their existing updater. The migration runs under the original lock, checks the previous signed installation or verifies the bundled game against `legacy.json`, and starts it using the new delivery path. Build 3 contains exactly the same game as build 4. Earlier games may take another launch to update. Leave both the original launcher and the v1 backup intact. A failed trial follows the original rollback path. Players without GitHub access for this first transfer or without an updater can install the new desktop package from the site.

Future game releases change only the v2 feed. Do not regenerate the migration, retire its assets or reuse its tag. The v2 verifier rejects migration payloads. Changes to the embedded public key or bootstrap protocol need their own compatibility plan.

The pinned Ed25519 key verifies the original UTF-8 bytes of `site/release.json` before parsing. Only a strictly higher build number from the fixed release repository can be installed. Only file names in the signed platform inventory are extracted. SHA-256 covers both the entire archive and each executable, library and data file. The staged directory is renamed on the same volume. On each subsequent launch the signed manifest and installed files are verified again. A failed launch before startup confirmation restores the last working game, with the bundled copy as final fallback. A clean exit during loading leaves a trial pending. A rejected build number must be superseded by a new release. Publish a known good game with a higher serial to roll back a bad public build. A crash after the title has reported success is a normal game crash.

Launch with `--no-update` for one run of the original bundled copy. Headless and capture runs automatically bypass the live update channel. Testing uses disposable profiles and explicit save directories. The separate operating system trust requirements still apply. The Windows binary is unsigned and the Mac bundle is ad-hoc signed without notarization.

## Publishing from the release Mac

The existing private key is kept only in `~/Library/Application Support/MajoRelease/desktop-ed25519.pem` (owner read/write). Keep a secure offline backup. Do not commit, upload or regenerate it. Only the matching verification key belongs in `tools/updater/public.pem`. The signing tool checks the public key before writing the release metadata. A missing private key needs recovery from backup. CI only verifies signatures.

1. Use a release branch with prepared client resources, the pinned web asset checkout, official Godot templates, Node 22+, Python 3.11+, Go 1.24+, and the Mac command line tools. Set `WEB` to the absolute path to that asset checkout. Update `client/project.godot` and increment the positive integer in `tools/updater/build.txt`, even for a hotfix. Commit the game and launcher before building. Keep the save identity and the compatibility handshake stable.
2. From a clean checkout of that commit, build the three artifacts. The packaging script checks the world map, nests the exported games beside the launchers and verifies the Mac bundle signature.

```sh
set -eu
mkdir -p .tmp
work=$(mktemp -d "$PWD/.tmp/publish-XXXXXX")
mkdir -p "$work"/win "$work"/mac "$work"/release
(
  cd client
  tools/godot.sh --headless --import
  tools/godot.sh --headless -s res://tools/ci/notices.gd -- --out="$work/notices.txt"
  tools/godot.sh --headless --export-release "Windows Desktop" "$work/win/majo-client.exe"
  tools/godot.sh --headless --export-release macOS "$work/mac/majo-client.zip"
  python3 tools/web/build.py --web "$WEB" --out "$work/browser"
)
(cd "$work/browser" && zip -q -0 -r "$work/release/majo-web.zip" .)
tools/updater/build.sh "$work" "$WEB"
```

3. Pick a fresh `client-v<version>-atelier.<revision>` tag in `TAG`. Sign the built packages and test the exported Mac game. This uses the signed archive and a temporary profile with a simulated older build number. It creates a journey using the bundled game and resumes it using the installed copy.

```sh
node tools/update-feed.mjs sign "$work/release" "$TAG"
node tools/update-feed.mjs verify
node --test tools/client-web.test.mjs client/tools/web/download.test.mjs
ditto -x -k "$work/release/majo-macos.zip" "$work/check"
export MAJO_TEST_ARCHIVE="$work/release/majo-macos.zip"
export MAJO_TEST_GAME="$(find "$work/check" -type f -path '*/Journey.app/Contents/MacOS/*' -print -quit)"
(cd tools/updater && go test -count=1 -timeout 12m ./...)
```

4. Publish the three exact `majo-*.zip` files and `SHA256SUMS` at that tag, targeting the full source commit recorded by the signing tool. Update the release links and commit `site/release.json` and `site/release.sig` together in the release PR. Do not reformat the signed file. CI compares GitHub asset digests, validates the website, and launches the actual Windows download before Pages can deploy. After deployment compare both `client-update-v2.json` and `client-update.json` with the staged output. Keep prior release assets available for manual recovery.

The signer derives the native plan digest from the two desktop packages and the Web export. To rehearse Pages, put the APK from `site/android.json` beside the three verified archives, unpack the Web export into `dist/play` in a clean staging workspace, then run the same steps as CI.

```sh
python3 tools/download-pieces.py dist "$work/release"
python3 tools/updater/parts.py "$work/release" --site dist
node tools/client-web.mjs stage
npm run verify:web
```

For an original-launcher smoke test, set `MAJO_TEST_OLD_ENTRY` to an unmodified v1 executable and `MAJO_TEST_MIGRATION` to its platform's signed migration ZIP. Run `go test -count=1 -run '^TestOriginalLauncher$' -v .` inside `tools/updater`. To cover a previously installed v1 update, also provide its signed envelope and archive in `MAJO_TEST_PRIOR_FEED` and `MAJO_TEST_PRIOR_ARCHIVE`. Use `MAJO_TEST_GAME` with an earlier inner executable and `MAJO_TEST_SITE` with a staged site path or `public` to run `TestDesktopPieces` without the archive fallback.
