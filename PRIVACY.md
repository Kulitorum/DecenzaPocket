# Privacy Policy for Decenza Pocket

**Last updated: December 8, 2026**

## Overview

Decenza Pocket is a companion app that lets you monitor and control your Decent
Espresso DE1 machine remotely, through the Decenza tablet app. We are committed to
protecting your privacy. **We do not collect, sell, or share any personal data, and
the app contains no advertising or third-party analytics or tracking.**

## What the app communicates with

Decenza Pocket communicates only with **your Decenza tablet**, through the tablet's
Remote Web Access link. That connection runs over Tailscale Funnel and is encrypted
end to end between your phone and your tablet. It carries power on/off commands,
machine status (temperature, water level, heating state) and the Decenza web
interface. There is no Decenza server in between.

## Permissions

- **Camera** — to scan the pairing QR code on your tablet. Frames are decoded on the
  phone and never stored or sent anywhere.
- **Internet** — to reach your tablet.
- **Notifications** — to tell you when your machine is ready.

The app does **not** use Bluetooth, location, the microphone, your contacts, or any
advertising identifier.

## Data storage

Only on your device: your tablet's Remote Web Access link and the sign-in cookies
it issues, kept in the iOS Keychain or Android app-private storage so the app and its
home-screen widget can reconnect. If your tablet requires an authenticator code, the
code is used only to sign in and is not stored.

## Third-party services

- **Tailscale** carries the encrypted connection to your tablet through its Funnel
  service. See https://tailscale.com/privacy-policy.

## Children's privacy

Decenza Pocket is not directed to children and does not knowingly collect data from
anyone.

## Open source

Decenza Pocket is open source. You can review the complete source code at:
https://github.com/Kulitorum/DecenzaPocket

## Contact

For questions about this privacy policy, please open an issue on GitHub:
https://github.com/Kulitorum/DecenzaPocket/issues

## Changes

Any changes to this privacy policy will be posted in this file and in the app's
repository.
