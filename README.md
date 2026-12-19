# IndieMRR

An open-source native macOS menu bar app and WidgetKit desktop widget suite that puts your indie app MRR, today's funnel numbers, and per-app breakdown right on your desktop from RevenueCat.

Built with Swift 6, SwiftUI, and WidgetKit. No Electron, no SaaS middleman, and zero third-party dependencies.

**[⬇ Download IndieMRR for macOS](https://github.com/benjagc2002/indiemrr/releases/latest/download/IndieMRR.dmg)** — signed and notarized by Apple, macOS 14 Sonoma or later. Open the disk image and drag IndieMRR to Applications. Or with Homebrew: `brew tap benjagc2002/tap && brew trust benjagc2002/tap && brew install --cask indiemrr`.

<p align="center"><img src="docs/edge-demo.gif" width="480" alt="Pointing at the bottom-left corner springs IndieMRR open"></p>

## Why IndieMRR?

Indie developers check their numbers constantly and love sharing clean MRR milestone screenshots — without keeping browser tabs open, giving API keys to third-party dashboards, or paying another monthly subscription just to read their own revenue.

**IndieMRR** stays quietly in your menu bar, polls RevenueCat API v2 every 30 minutes (and on wake), keeps a tiny local daily MRR history for 30-day deltas and sparklines, and feeds three native desktop widgets in **Automatic**, **Light**, **Dark**, and **Glass** appearance modes.

## Screenshots

### Lives at the screen edge

IndieMRR hides in a screen corner, the notch or a screen edge (default: bottom-left corner) and springs open when you point at it: MRR, the 30-day change, progress to your goal and a small MRR curve. Click to open the menu bar panel. Pick the spot, size and display in Settings.

| Bottom-left corner, open | Settings |
| :---: | :---: |
| <img src="docs/edge-corner.png" width="320" alt="IndieMRR open in the bottom-left corner"> | <img src="docs/edge-settings.png" width="300" alt="Edge settings"> |

### Desktop Widgets

| Widget | Light | Dark | Glass |
| :--- | :---: | :---: | :---: |
| **MRR** (Small) | ![MRR Light](docs/widget-mrr-light.png) | ![MRR Dark](docs/widget-mrr-dark.png) | ![MRR Glass](docs/widget-mrr-glass.png) |
| **Today** (Small) | ![Today Light](docs/widget-today-light.png) | ![Today Dark](docs/widget-today-dark.png) | ![Today Glass](docs/widget-today-glass.png) |
| **Apps** (Medium) | ![Apps Light](docs/widget-apps-light.png) | ![Apps Dark](docs/widget-apps-dark.png) | ![Apps Glass](docs/widget-apps-glass.png) |

### Menu Bar Popover

| Light | Dark | Glass |
| :---: | :---: | :---: |
| ![Popover Light](docs/popover-light.png) | ![Popover Dark](docs/popover-dark.png) | ![Popover Glass](docs/popover-glass.png) |

All screenshots above are generated offline from built-in Demo Mode (`-demo YES`) using synthetic sample apps (`Lumen`, `Fjord`, `Tallies`).

## Features

- **Three native WidgetKit desktop widgets**
  - **MRR (Small)**: Total MRR summed across your RevenueCat projects, 30-day delta pill (green/red), and 30-day trend sparkline.
  - **Today (Small)**: New customers, active trials, active subscriptions, and 28-day revenue as returned by RevenueCat's overview endpoint.
  - **Apps (Medium)**: Top 3 projects by MRR with proportional bars plus trial and active subscription counts.
- **Screen-edge shape** — a borderless, always-on-top black shape built on EdgeKit: it lives hidden at a corner, the notch or a left/right/bottom edge, springs open on hover with the MRR curve (corner and notch) or three extra metrics (drawer), never takes focus, steps aside for full-screen apps and for any app that reserves the middle of the right edge. The eye button in the panel footer hides or shows it; the goal and the spot are set in Settings.
- **Menu bar companion** — displays your compact MRR right in the menu bar (`LSUIElement`), opens a clean overview popover, and provides quick access to Settings and manual refresh.
- **Multi-key & multi-project support** — connect one or more RevenueCat API v2 secret keys; projects are automatically listed, deduplicated, and summed.
- **Local 30-day history** — since RevenueCat's overview endpoint is a point-in-time snapshot, IndieMRR stores daily per-project MRR totals locally in Application Support (`history.json`) to power the sparkline and 30-day delta.
- **Staleness & empty states** — widgets display a clear *"Open IndieMRR to add your RevenueCat key"* prompt before setup and a subtle **Stale** badge if data is older than 2 hours.
- **Four appearance modes** — Automatic (follows macOS light/dark), Light (`#F6F6F7`), Dark (pure `#000`), and Glass (translucent material via `containerBackground` that falls back to Dark when *Reduce transparency* is enabled).

## Setup: RevenueCat API v2 Secret Key

IndieMRR uses RevenueCat's **API v2** endpoints (`/v2/projects` and `/v2/projects/{project_id}/metrics/overview`) with a read-only secret key (`sk_…`).

1. Open the [RevenueCat Dashboard](https://app.revenuecat.com) and go to **Project Settings → API keys** (or **Account Settings → Secret API keys** for multi-project access).
2. Under **Secret API keys (v2)**, click **+ New**.
3. Give the key a name (for example, `IndieMRR Read-Only`).
4. Grant **Read-only** access to **Charts & Metrics → Overview** (`charts_metrics:overview:read`) and project listing. No write permissions are needed.
5. Copy the generated `sk_…` key.
6. Open **IndieMRR** from your menu bar → **Settings**, paste the key, click **Test Key** to verify permissions, and click **Add Key**.

> If a key returns HTTP `403`, IndieMRR explicitly reports that the key lacks `charts_metrics:overview:read` permission.

## Build from Source

### Requirements

- macOS 14.0 (Sonoma) or later
- Xcode 16 or later
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)

### Local Ad-Hoc Build & Tests (No Apple Developer Team Required)

```bash
xcodegen generate
xcodebuild -scheme IndieMRR -destination 'platform=macOS' build test
```

By default, clean checkouts build with ad-hoc signing (`CODE_SIGN_IDENTITY = -`) so anyone can build the app and run the XCTest suite locally without configuring a signing team.

### Signing for Desktop Widgets (`Local.xcconfig`)

macOS WidgetKit generally requires a signed Apple Developer Team ID and the App Group entitlement (`group.io.github.benjagc2002.indiemrr`) for desktop widgets to appear in the widget gallery and read snapshots from the host app.

1. Copy the template config (your `Local.xcconfig` is gitignored so your Team ID is never committed):
   ```bash
   cp Local.xcconfig.example Local.xcconfig
   ```
2. Set `DEVELOPMENT_TEAM = YOUR_TEAM_ID` in `Local.xcconfig`.
3. Regenerate and build:
   ```bash
   xcodegen generate
   xcodebuild -scheme IndieMRR -configuration Release -destination 'platform=macOS' build
   ```
4. Launch `IndieMRR.app`, add your RevenueCat key in Settings, then right-click your macOS desktop → **Edit Widgets** → search for **IndieMRR** to add **MRR**, **Today**, or **Apps**.

### Demo Mode & Snapshot Export

Preview the app locally with synthetic data (no Keychain access or network calls):

```bash
open -g -a /path/to/IndieMRR.app --args -demo YES
```

Export all popover and desktop widget screenshots offscreen to PNG:

```bash
/path/to/IndieMRR.app/Contents/MacOS/IndieMRR -demo YES -snapshot ./snapshots
```

### Headless refresh

Refresh the snapshot without opening any UI (no window, edge panel or menu-bar item), e.g. from a script or another tool that reads `snapshot.json`:

```bash
/path/to/IndieMRR.app/Contents/MacOS/IndieMRR -refreshSnapshot
```

It loads your keys from the Keychain, runs the same refresh as the app (a key that fails is reported in the snapshot while the others still count), writes `snapshot.json` to the App Group container and to `~/Library/Application Support/IndieMRR/`, and exits. Exit code `0` = refreshed, `1` = no keys saved or every key failed (the previous snapshot is left untouched).

## Privacy & Security

- **Keychain only** — your RevenueCat `sk_…` secret keys are stored exclusively in the host app's local macOS Keychain (`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`).
- **Zero secrets in widgets or App Groups** — the host app fetches metrics and writes only a non-secret JSON snapshot (`snapshot.json`) to the shared App Group container (`group.io.github.benjagc2002.indiemrr`). The WidgetKit extension never receives or reads API keys.
- **Direct connections only** — IndieMRR only communicates with `https://api.revenuecat.com`.
- **No analytics or telemetry** — zero tracking, zero crash reporters, and zero third-party SDKs.

## Roadmap

- **App Store Connect sales & proceeds source** — pull subscription and paid-app proceeds directly from App Store Connect alongside RevenueCat.
- **Configurable currency conversion** — normalize mixed-currency portfolios into a single display currency.
- **Launch at login & milestone notifications** — optional native macOS notifications when you cross MRR milestones.

## License

MIT License. See [LICENSE](LICENSE) for details.
