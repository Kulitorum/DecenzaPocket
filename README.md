# DecenzaPocket

Companion phone app for [Decenza](https://github.com/Kulitorum/Decenza) — a modern controller for Decent DE1 espresso machines.

![Platform](https://img.shields.io/badge/platform-iOS%20%7C%20Android-blue)
![Qt](https://img.shields.io/badge/Qt-6.12.1-green)
![License](https://img.shields.io/badge/license-GPL--3.0-orange)
![CI](https://img.shields.io/github/actions/workflow/status/Kulitorum/DecenzaPocket/android-release.yml?label=Android)
![CI](https://img.shields.io/github/actions/workflow/status/Kulitorum/DecenzaPocket/ios-release.yml?label=iOS)

## Overview

DecenzaPocket reaches Decenza through Decenza's Remote Web Access (Settings → Network), at home or away. Pair it by scanning the remote-access QR code on Decenza's Network card. No other server is involved.

## Features

- **Decenza on your phone** — the full Decenza web interface
- **Power control** — wake and sleep your DE1 from anywhere
- **Ready alert** — Android alerts when the machine reports Ready; iOS notifies at the estimated ready time
- **Home-screen widget** — one-tap power toggle (Android & iOS), refreshed every 15 minutes

## Download

- **Android**: the APK from [Releases](https://github.com/Kulitorum/DecenzaPocket/releases)
- **iOS**: TestFlight / App Store

Requires a Decenza release with Remote Web Access.

## Building

Qt version: [`qt-version.txt`](qt-version.txt), the only place it is written; CMake and CI read it. Modules: Core, Gui, Qml, Quick, QuickControls2, Network, Multimedia, Svg, WebView.

Open `CMakeLists.txt` in Qt Creator and build for iOS or Android.

## CI/CD

On a `v*` tag:
- **Android**: signed APK uploaded to GitHub Releases
- **iOS**: IPA uploaded to App Store Connect and attached to the GitHub Release

## License

This project is licensed under the GNU General Public License v3.0 — see [LICENSE](LICENSE) for details.
