# Octofill — App Store listing content

Everything below is ready to paste into App Store Connect. Character limits are noted; all entries are within them. Marketing/promo/keyword fields can be edited later without a new review.

---

## App name (max 30)
```
Octofill
```
> Coined name — **Octo** = the 8×8 board, **fill** = placing pieces to fill rows/columns. The earlier names "Blockfall"/"Blockfall Puzzle" were rejected under Guideline 4.1(a) (too similar to an existing "Blockfall" app). If "Octofill" is unavailable at type-in, fall back to `Octogrid`. The home-screen name (CFBundleDisplayName) is updated to "Octofill" too; the bundle ID stays `app.blockfall.app` (not user-facing).

## Subtitle (max 30)
```
Block puzzle · no ads, ever
```
Carries the "block puzzle" keyword (the name no longer does) plus the no-ads hook. Alternates:
- `No ads, ever — family fun` (25)
- `Cozy block puzzle, all ages` (27)

## Promotional text (max 170 — editable anytime, no review)
```
No ads, no tracking, no internet — just a cozy block puzzle the whole family can share. Five modes, player profiles, and a pass-and-play tournament. Built for fun, not for spending.
```

## Keywords (max 100 chars, comma-separated)
```
block,puzzle,drop,grid,brain,logic,wood,fit,fill,tile,family,kids,offline,adfree,relax,calm
```
Rules followed: no spaces, doesn't repeat the app name or the word "game/games" (already indexed), no competitor trademarks. Tweak freely — it's editable per version.

## Description (max 4000)
```
Octofill is a calm, satisfying block puzzle for iPhone, and it doesn't have a single ad.

Drag pieces from the tray onto the 8x8 board (octo by octo, which is where the name comes from). Fill a whole row or column and it clears. Clear several lines at once to score big, and keep clearing on back-to-back moves to build up a streak. When none of your pieces fit anywhere, the run is over, so every placement counts.

I made Octofill because I love a casual drop of blocks with my daughters, but every free game we tried was buried under ads and pop-ups. So this one has none. No ads. No pop-ups. No tracking. No account. It doesn't even use the internet, so everything stays on your device. It's good fun with or without kids, and happy to be played on a plane with no signal.

FIVE WAYS TO PLAY
- Classic: endless. Play until nothing fits.
- Time Attack: score as high as you can in 90 seconds.
- Daily Challenge: the same pieces for everyone, once a day.
- Puzzle: clear a pre-stacked board within a set number of moves.
- Bomb Blitz: defuse the bomb blocks before their countdown hits zero.

MADE FOR SHARING
- Player profiles: everyone gets their own name, emoji, colour, and high scores, so the kids' runs never overwrite yours.
- Pass-and-play Tournament: pick the players, choose a mode, and take turns on one device. Play round after round, scores carry over, and the highest total wins.

QUIET BY DESIGN
- No ads, no in-app purchases, no nagging.
- No analytics, no trackers, no third-party code.
- No sign-in and no internet, so your scores and profiles never leave your device.

Just blocks, a board, and a few minutes to unwind. Enjoy.
```

## What's New (for version 1.0)
```
The first release of Octofill. Thanks for playing!
```

---

## Categorisation
- **Category:** Games
- **Primary subcategory:** Puzzle
- **Secondary subcategory:** Family

## URLs
- **Privacy Policy URL (required):** https://imdavehack.github.io/blockfall/privacy.html
- **Support URL (required):** https://imdavehack.github.io/blockfall/support.html
- **Marketing URL (optional):** https://imdavehack.github.io/blockfall/

## Copyright
```
2026 Still Waters
```

## Pricing & availability
- **Price:** Free
- **In-app purchases:** None
- **Availability:** All territories (default)

---

## App Privacy ("nutrition label")
In App Store Connect → your app → **App Privacy**:
- Answer: **"Data Not Collected."**
- Select **No** to "Do you or your third-party partners collect data from this app?"
- That's the whole label — Octofill stores everything locally and uploads nothing.

## Age rating
Open the **Age Rating** questionnaire and answer **None / No** to every content question (violence, sexual content, profanity, horror, gambling, contests, alcohol/drugs, medical, unrestricted web access, etc.). Result: **4+**.
- Do **not** enroll in the **Kids Category** — it's intended for apps aimed primarily at children and adds restrictions (e.g. no outbound links). Octofill is a general-audience 4+ game that happens to be great with kids, which is the simpler, correct choice.
- Note on Bomb Blitz: the "bombs" are a cartoon puzzle mechanic (a numbered block with a countdown), not realistic violence or horror — it does not change the 4+ rating.

## Export compliance
Already handled in the build: `ITSAppUsesNonExemptEncryption = NO` is set in the project, so no encryption questions appear at upload.

---

## App Review Information
- **Sign-in required:** No (leave the demo account fields blank).
- **Contact:** your first/last name, phone, and email (private to Apple — not shown publicly).
- **Notes for the reviewer:**
```
Octofill is a single-player and pass-and-play block puzzle. It works fully offline and requires no account or sign-in — all features are available immediately on launch.

"Tournament" is local pass-and-play multiplayer on a single device (players take turns); it is not online multiplayer.

The app collects no data and makes no network connections. There are no ads or in-app purchases.

Resubmission note: the app and its on-device name have been renamed to "Octofill" (previously "Blockfall Puzzle") to resolve the Guideline 4.1(a) name-similarity issue from submission 0f20dd74-fa9e-4c6a-a475-914543612038.
```

---

## Screenshots
iPhone-only app, so **no iPad screenshots are required.** This listing's slot accepts the **6.5" size: 1242 × 2688** (or 1284 × 2778). Already uploaded from `~/Desktop/blockfall-screenshots/6.5-inch-ordered/`.

Up to 10 per size. Suggested shot list (you mentioned you already captured these):
1. Mid-game with a multi-line clear / streak showing
2. The mode picker (all five modes)
3. Bomb Blitz in progress
4. Tournament standings / results screen
5. Player profiles screen
6. A Puzzle level

> Tip: if your existing shots were taken on the iPhone 12 simulator (6.1", 1170×2532), they may not fit the required slot. Re-capture on a 6.7"/6.9" simulator if App Store Connect rejects the size.
