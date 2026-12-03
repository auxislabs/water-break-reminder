# Water Break

Hourly reminder to take a break and drink water, for macOS and Android. It lives in the menu bar and shows a gentle chime, a notification and a full-screen reminder on every display.

## Install (macOS)

Download the latest `.dmg` from [Releases](https://github.com/auxislabs/water-break-reminder/releases) and follow the steps in the release notes.

## Finding the app

Water Break shows in the Dock and in the menu bar (the water drop). Closing the window keeps it running. If you hide the Dock icon (Settings → Show in Dock), open it from the water drop in the menu bar, or search for **Water Break** in Spotlight (Cmd+Space). If the water drop is hidden behind the MacBook notch, Spotlight always works.

## Reporting a crash

1. Make the app crash once more, so the logs are fresh.
2. Open **Terminal** (Cmd+Space, type "Terminal", press Return).
3. Paste this and press Return:

```bash
D=~/Desktop/WaterBreakLogs; mkdir -p "$D"
find ~/Library/Logs/DiagnosticReports /Library/Logs/DiagnosticReports -iname "Water Break*" -mtime -7 -exec cp {} "$D"/ \; 2>/dev/null
log show --last 2h --style compact --predicate 'process == "Water Break" OR eventMessage CONTAINS[c] "Water Break"' > "$D/system-log.txt" 2>&1
{ sw_vers; uname -m; ls -ld "/Applications/Water Break.app"; codesign -dv "/Applications/Water Break.app" 2>&1 | grep -E "Signature|Identifier"; } > "$D/mac-info.txt" 2>&1
cd ~/Desktop && rm -f WaterBreakLogs.zip && zip -rq WaterBreakLogs.zip WaterBreakLogs && echo "Done: send ~/Desktop/WaterBreakLogs.zip"
```

4. [Open an issue](https://github.com/auxislabs/water-break-reminder/issues/new), say when it crashes (at launch, when a reminder appears, on Hydrated, Snooze or Skip) and attach `WaterBreakLogs.zip` from your Desktop.

The zip contains the macOS crash reports for Water Break from the last 7 days, the app's system log from the last 2 hours, and your macOS version and Mac type. It includes your Mac username in file paths, nothing else personal, and nothing is uploaded until you attach it.

If macOS says the app **"could not verify"** or **"is damaged"**, it's not a crash: see the install steps in the release notes, or run `xattr -dr com.apple.quarantine "/Applications/Water Break.app"` and open it again.

## Development

```bash
flutter test --coverage                                   # Dart tests
(cd macos && xcodebuild test -workspace Runner.xcworkspace -scheme Runner -destination 'platform=macOS')
(cd android && ./gradlew :app:testDebugUnitTest)          # Kotlin tests
```
