#!/bin/zsh
set -euo pipefail

if (( $# != 1 )); then
    print -u2 'Usage: RunLibrarySimulatorQA.zsh <booted iPhone simulator UDID>'
    exit 2
fi

device=$1
project_root=${0:A:h:h:h}
workspace=$(mktemp -d)
app="$workspace/Neptune Library QA.app"
bundle="dev.neptune.qa.library.run-$(uuidgen | tr '[:upper:]' '[:lower:]')"
installed=0
cleanup() {
    if (( installed )); then
        xcrun simctl uninstall "$device" "$bundle" >/dev/null 2>&1 || true
    fi
    rm -rf "$workspace"
}
trap cleanup EXIT
mkdir -p "$app"
cat > "$app/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>LibraryQA</string>
<key>CFBundleIdentifier</key><string>$bundle</string>
<key>CFBundleName</key><string>Neptune Library QA</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>MinimumOSVersion</key><string>17.0</string>
<key>UILaunchScreen</key><dict/>
<key>UIDeviceFamily</key><array><integer>1</integer></array>
</dict></plist>
PLIST

xcrun --sdk iphonesimulator swiftc -j 2 -parse-as-library \
    -target "$(uname -m)-apple-ios17.0-simulator" \
    -sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" \
    "$project_root/scripts/qa/LibrarySimulatorQA.swift" \
    "$project_root/iOS/Library.swift" "$project_root"/Shared/*.swift -o "$app/LibraryQA"
xcrun simctl install "$device" "$app"
installed=1

container=$(xcrun simctl get_app_container "$device" "$bundle" data)
result="$container/Documents/qa-result.txt"
run_phase() {
    local expected=$1
    shift
    xcrun simctl launch "$device" "$bundle" "$@"
    for attempt in {1..30}; do
        if [[ -f "$result" ]] && grep -q "$expected" "$result"; then
            cat "$result"
            if grep -q '^FAIL ' "$result"; then
                return 1
            fi
            return 0
        fi
        sleep 1
    done
    [[ ! -f "$result" ]] || cat "$result"
    print -u2 "Timed out waiting for $expected"
    return 1
}

run_phase 'queued an intact real PDF tile archive'
xcrun simctl terminate "$device" "$bundle"
run_phase 'restored four local documents' --verify-restart
