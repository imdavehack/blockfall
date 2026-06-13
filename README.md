# Blockfall

A block-puzzle game for iOS. Drag pieces from the tray onto the 8x8 board; complete rows or columns to clear them. Clearing multiple lines at once scores more, and consecutive clearing moves build a streak multiplier. The run ends when none of the remaining pieces fit.

No ads, no analytics, no network access. High score and the in-progress game are stored on-device.

Original implementation: all code, artwork, and the icon are generated for this project. Only the genre mechanics (shared by many block-puzzle games) are in common with other titles.

## Project layout

- `Blockfall.xcodeproj` - Xcode project (iOS 17+, iPhone, portrait)
- `Blockfall/GameEngine.swift` - pure game logic: board, pieces, clears, scoring
- `Blockfall/GameState.swift` - observable game state, persistence, haptics triggers
- `Blockfall/GameView.swift` - board, drag-and-drop, tray, score, game-over UI
- `Blockfall/Theme.swift` - colours and block/piece rendering
- `tools/make-icon.swift` - regenerates the app icon (`swift tools/make-icon.swift <out.png>`)
- `tools/engine-check.swift` - engine sanity checks (`cp tools/engine-check.swift /tmp/ec/main.swift && swiftc Blockfall/GameEngine.swift /tmp/ec/main.swift -o /tmp/engine-check && /tmp/engine-check`)

## Run in the simulator

```bash
xcodebuild -project Blockfall.xcodeproj -scheme Blockfall \
  -destination 'platform=iOS Simulator,name=iPhone 17' build
```

Or open `Blockfall.xcodeproj` in Xcode and press Run.

## Put it on your iPhone via TestFlight

Requires a paid Apple Developer Program membership (AUD ~$149/yr).

1. Open `Blockfall.xcodeproj` in Xcode. Select the Blockfall target > Signing & Capabilities, tick "Automatically manage signing", and pick your Team.
2. Check the bundle identifier (`au.com.betterlabs.blockfall`). It must be globally unique; change it if it clashes with anything you own.
3. In App Store Connect (appstoreconnect.apple.com) > Apps > "+" > New App: pick iOS, any name (e.g. Blockfall), the bundle ID from step 2, and an SKU (e.g. `blockfall-001`).
4. In Xcode, select "Any iOS Device (arm64)" as the destination, then Product > Archive.
5. When the Organizer opens, click "Distribute App" > "TestFlight & App Store" (or "TestFlight Internal Only") > Upload.
6. In App Store Connect > your app > TestFlight, wait for the build to finish processing (usually 5-15 minutes). Export compliance is already answered in the build (`ITSAppUsesNonExemptEncryption = NO`), so no extra questions should appear.
7. Create an Internal Testing group, add your own Apple ID as a tester, and add the build to the group.
8. Install TestFlight on your iPhone, accept the invite, and install Blockfall.

Internal-tester builds do not go through App Review. TestFlight builds expire after 90 days; upload a new build (bump the build number in the target's General tab) when one expires.

### No paid membership?

With a free Apple ID you can skip TestFlight: plug in your iPhone, select it as the run destination in Xcode, and press Run. The app installs directly but expires after 7 days, after which you just run it again.
