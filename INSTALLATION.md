# Install Neptune from GitHub

[Deutsche Anleitung](INSTALLATION-DE.md) · [Troubleshooting](TROUBLESHOOTING.md)

Neptune is delivered as source code. Xcode builds and signs it for your own devices. For a first look, use the simulator and skip signing.

## 1. Check what you need

| Requirement | What to check |
|---|---|
| Mac | Apple silicon. In the Apple menu, open **About This Mac**. |
| macOS and Xcode | The verified setup uses Xcode 27.2. Apple lists macOS Tahoe 26.6 or later for that Xcode version. If your device runs a newer OS, check which Xcode supports it. [Apple compatibility table](https://developer.apple.com/xcode/system-requirements) |
| Storage | Budget roughly 35 GB free as a starting point for Xcode, builds and both runtimes. This is a planning estimate. Check **System Settings → General → Storage** and the download sizes Xcode shows. |
| iPhone and Watch | iOS 17 and watchOS 10 are Neptune's deployment minimums. Your particular Watch and iPhone must also pair with each other. Have a data-capable USB cable handy. |
| Accounts | A GitHub account with access to the private repository. A separate Apple Account is required for device signing. A free Personal Team can provision your own devices. |
| Git | For Terminal, run `git --version`. If macOS offers to install the Command Line Tools, accept, or run `xcode-select --install`. GitHub Desktop and ZIP are alternatives. |

## 2. Accept access and download the project

1. Ask the owner to invite your exact GitHub username. Sign into that account in your browser and open the invitation from email or GitHub notifications. Accept it, then confirm you can see the file list at [sytoxxx/Neptune](https://github.com/sytoxxx/Neptune).
2. Pick **one** download method below.

### Terminal

Open **Applications → Utilities → Terminal**. Install [GitHub CLI](https://cli.github.com/) if `gh --version` fails. With Homebrew already installed, use `brew install gh`. The login command opens a browser. Use the same GitHub account that accepted the invitation.

```bash
gh auth login --hostname github.com --git-protocol https --web
gh auth setup-git
gh auth status
mkdir -p ~/Developer
cd ~/Developer
git clone https://github.com/sytoxxx/Neptune.git
cd Neptune
open Neptune.xcodeproj
```

Open the project's **Releases** page if the owner gave you a versioned candidate. To use that exact source, run `git fetch --tags` and `git switch --detach TAG` from the clone, replacing `TAG` with the printed version. Use `git switch main` to return to the development branch.

### GitHub Desktop

Install [GitHub Desktop](https://desktop.github.com/) and sign in to GitHub.com. Select **File → Clone Repository → URL**, paste `https://github.com/sytoxxx/Neptune.git`, choose a local path, and select **Clone**. Open the resulting folder in Finder and double-click **Neptune.xcodeproj**. [GitHub cloning guide](https://docs.github.com/en/repositories/creating-and-managing-repositories/cloning-a-repository)

### ZIP

On the repository page select **Code → Download ZIP**, or use **Source code (zip)** on the desired release page to get that exact version. Double-click the ZIP in Downloads, move the extracted folder to a location you can find, and open **Neptune.xcodeproj** inside it. Download a new ZIP for each update. [GitHub archive guide](https://docs.github.com/en/repositories/working-with-files/using-files/downloading-source-code-archives)

## 3. Install Xcode and try the simulator

1. Install Xcode from the Mac App Store or get the required version from [Apple Developer Downloads](https://developer.apple.com/download/all/). Open Xcode once and complete its first-launch setup.
2. Open **Xcode → Settings → Components** and install the iOS simulator runtime. Install watchOS there too if you want to run the Watch simulator.
3. Reopen **Neptune.xcodeproj** if needed. The Xcode toolbar's scheme selects what to build and the run destination selects where to run it. Pick **Neptune** and an iPhone simulator, then **Product → Run** (⌘R). For Watch, select **Neptune Watch** and a watchOS simulator.
4. To check the command-line setup, run the following in the project folder. Replace the developer directory if your Xcode is installed elsewhere.

```bash
xcodebuild -version
xcodebuild -list -project Neptune.xcodeproj
xcodebuild -project Neptune.xcodeproj -scheme Neptune -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
xcodebuild -project Neptune.xcodeproj -scheme 'Neptune Watch' -destination 'generic/platform=watchOS Simulator' CODE_SIGNING_ALLOWED=NO build
swift test
```

If Terminal uses a different Xcode, prefix a command with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` to select this copy for that invocation.

## 4. Set up signing for both apps

1. Open **Xcode → Settings → Accounts**, add your Apple Account and sign in. Xcode displays your **Personal Team** when you sign in with a free account.
2. Open the Project navigator (⌘1). Select the blue **Neptune** project icon. In the editor sidebar select **Neptune** under **PROJECT**, then open **Build Settings** and select **All**. Search for `NEPTUNE_BUNDLE_ID`.
3. Double-click the value and replace `com.example.neptune` with a unique reverse-DNS value you will keep, such as `com.yourname.neptune` with your own name or suffix. Expand the setting and ensure **Debug** and **Release** agree.
4. Under **TARGETS**, select **Neptune → Signing & Capabilities**. Enable **Automatically manage signing** and select your Personal Team. Repeat for **Neptune Watch** with the same team.
5. Check the relationship in Signing & Capabilities or Build Settings. The phone app uses your base ID. The Watch app appends `.watchkitapp`, and its `WKCompanionAppBundleIdentifier` equals the base ID exactly. The project already derives both from the shared setting. Keep those expressions in place.

## 5. Install on iPhone

1. Unlock the iPhone, connect it to the Mac using a data cable, and approve **Trust This Computer** on the phone if asked. Enter your iPhone passcode. Follow any pairing prompts in **Xcode → Window → Device Hub**. Older Xcode versions may call this **Devices and Simulators**.
2. When Xcode requests Developer Mode, on iPhone open **Settings → Privacy & Security → Developer Mode**. Enable it, restart, and confirm after startup. If the switch is missing, start pairing in Xcode first.
3. Select the **Neptune** scheme and your named physical iPhone in the toolbar. Click Run or use ⌘R. Check the Xcode issue navigator if signing fails. On first launch, follow the device's developer-trust prompt if present, or find the signed profile in **Settings → General → VPN & Device Management** when the phone directs you there.
4. After the build installs, confirm Neptune opens from the iPhone Home Screen. Work through [device and signing fixes](TROUBLESHOOTING.md) if it fails. [Apple Developer Mode guide](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device)

## 6. Install the Watch companion

1. In the iPhone **Watch** app confirm the Watch is paired. Keep it close, awake and unlocked while setting up. Enable Bluetooth and Wi-Fi.
2. In Xcode Device Hub, start pairing the Watch if prompted. Approve trust on both devices if asked. On Watch, open **Settings → Privacy & Security → Developer Mode**, enable it and confirm after restart.
3. After installing the iPhone app, look under **My Watch → Available Apps** in the iPhone Watch app. If Neptune is listed, tap **Install**. If the app does not appear, use the **Neptune Watch** scheme in Xcode, choose the named Watch as destination, and Run. Confirm **Neptune** appears in the Watch app list and opens.
4. Open Neptune on the iPhone and check its **Watch** tab. Test with a synthetic document before relying on the app. [Apple device pairing guide](https://developer.apple.com/documentation/xcode/managing-your-simulated-and-physical-devices-in-device-hub)

## 7. First use

1. On iPhone, select **Library → Add → Import from Files** to choose a PDF, PNG or JPEG. For an image in the photo library, choose **Import Photo**. Imports must be within 150 MiB and, for PDFs, at most 200 pages. Encrypted PDFs are refused.
2. Tap the library item to preview it. Choose **Send to Apple Watch**. The system schedules delivery. Use the iPhone **Watch** tab to see progress. Confirm it appears in the Watch inventory after acknowledgement and open it on the Watch.
3. Use page controls to navigate, turn the Digital Crown to zoom, and drag to pan. Double-tap to change zoom. Use the viewer's adjustment controls for brightness and contrast. Stored copies can be opened offline once delivered.
4. Review the privacy settings before relying on a trigger. The privacy clock replaces the viewer when content is hidden. Tap **Show Document** to resume when available. Run the [physical-device acceptance checks](TESTING.md#physical-device-acceptance-checklist-not-yet-executed) for your pair.

## 8. Update or renew a Personal Team build

Keep the same signing team and bundle identifier, and install over the existing apps. Keep independent copies of important originals because Neptune excludes its library from system backups. Deleting the app can remove its local data.

For a clone, quit Xcode and check the Git status. Store tracked local signing changes in a temporary stash before pulling. Use a uniquely named stash and restore it only if you created it.

```bash
cd ~/Developer/Neptune
git status --short
git diff -- Neptune.xcodeproj/project.pbxproj
```

Run the stash command only if the diff shows changes you made to signing. Check the command confirms it saved a new stash before pulling.

```bash
git stash push -m "Neptune local signing" -- Neptune.xcodeproj/project.pbxproj
```

```bash
git switch main
git pull --ff-only origin main
```

If you saved a stash, run `git stash list`, find the entry named “Neptune local signing” and run `git stash apply 'stash@{N}'` with its listed number. Then run `open Neptune.xcodeproj`.

If applying the stash conflicts, keep the stash, inspect `git status`, and reapply your signing values in Xcode after resolving the project-file conflict. Never commit your Team ID or provisioning assets. For a ZIP, extract a fresh copy and enter the same signing values there. Run the iPhone and, if needed, Watch scheme again.

Apple's free provisioning expires after seven days. Reconnect and rebuild with the same identity to renew. Apple also limits Personal Teams to three registered devices, three apps per device and ten active App IDs, with a seven-day expiry on device and App ID registrations. TestFlight requires paid program membership. [Apple Personal Team limits](https://developer.apple.com/help/account/basics/about-your-developer-account)
