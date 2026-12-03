# Watch viewer simulator verification

The fixture generator creates a two-page synthetic document with small text, a manifest and
JPEG tiles. Use it with a disposable watchOS simulator whose Neptune library is empty.
It exercises loading files already stored on the Watch. Use a paired physical Watch for
WatchConnectivity delivery and acknowledgements.

## Set up the fixture

Run from the repository root. Boot a Watch simulator in Device Hub and substitute its UUID from
`xcrun simctl list devices booted`. The app path below uses an explicit derived data directory
so the simulator build goes to a known location.

```sh
watch_id=PASTE_WATCH_SIMULATOR_UUID_HERE
qa_dir="$(mktemp -d "${TMPDIR:-/tmp}/neptune-watch.XXXXXX")"
xcodebuild -project Neptune.xcodeproj -scheme 'Neptune Watch' \
  -destination 'generic/platform=watchOS Simulator' \
  -derivedDataPath "$qa_dir/build" CODE_SIGNING_ALLOWED=NO build
app="$qa_dir/build/Build/Products/Debug-watchsimulator/Neptune Watch.app"
bundle=com.example.neptune.watchkitapp
xcrun simctl install "$watch_id" "$app"
swift scripts/render_watch_fixture.swift "$qa_dir/fixture"
```

If Neptune is open, close it before seeding the data. Use the same terminal for these commands.
The subshell stops if its copy would overwrite an existing library.

```sh
(
  set -e
  data="$(xcrun simctl get_app_container "$watch_id" "$bundle" data)"
  library="$data/Library/Application Support/Neptune"
  mkdir -p "$library"
  if [ -n "$(ls -A "$library")" ]; then
    printf '%s\n' 'Choose a disposable simulator with an empty Neptune library.' >&2
    exit 1
  fi
  cp -R "$qa_dir/fixture/." "$library/"
  xcrun simctl launch "$watch_id" "$bundle" -watchOnboarded YES
)
```

## Checks

1. Open **Field Notes** in the Watch library. Compare the first page heading, **Coastal Survey**, to the second, **Observation Log**.
2. On the second page, double-tap the page to zoom, drag to pan, then scroll over the Crown in Device Hub to change the zoom again.
3. Open image adjustments. Decrease brightness and increase contrast. Dismiss the sheet and compare the page, then use **Reset** to restore the defaults.
4. Tap the eye-slash control. Confirm the document is hidden. Tap **Show Document** and confirm the same reading position.
5. Close the document, terminate and relaunch the app, then reopen **Field Notes**. Confirm the page number, offset and zoom restore.

On December 3, 2026, the Series 12 (42 mm) running watchOS 27.2 displayed both pages with
its companion simulator disconnected. Page navigation, double-tap and simulated Crown zoom,
panning, brightness and contrast changes, and manual hide and resume worked. Reopening the
document after relaunch restored the second page and its zoom and pan. The fixture also opened
on the Ultra 4 (49 mm) running watchOS 27.2, where the normal and privacy layouts were reviewed.
Simulator screenshots show a locally seeded document.
See [TESTING.md](../TESTING.md) for physical-device coverage.
