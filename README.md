# GTV Remote

A small, native iPhone remote for Google TV / Android TV devices. It speaks the
**Android TV Remote Service v2** protocol directly over your local Wi-Fi — the
same protocol the official Google TV phone app uses. No hardware dongle and no
Google Cast SDK are required.

> This is a hobby project built on an **undocumented** protocol. It works on
> Chromecast with Google TV, NVIDIA Shield and most Android/Google TVs, but a
> TV firmware update can change the protocol and break it.

## What's in the first version

- Automatic discovery of TVs on the LAN (Bonjour, `_androidtvremote2._tcp`)
- Manual IP entry as a fallback
- One-time pairing with the 6-character code shown on the TV
- D-pad, OK/Select, Back, Home, Menu and Power
- Volume up/down and mute, with press-and-hold repeat on the D-pad and volume
- Media keys: play/pause, stop, previous, next, rewind and fast-forward
- TV keyboard: IME text entry, key-press fallback, and a click-a-letter mode for Disney+'s custom TV keyboard
- One-tap shortcuts for YouTube, Netflix, Prime Video, Disney+ and Apple TV
- All remote controls and shortcuts fit on one screen, with no scrolling
- Remembers the last TV and reconnects on launch

## Requirements

- Xcode 15 or newer, iOS 16+ deployment target
- An iPhone and a Google TV / Android TV on the **same Wi-Fi network**
- The TV must have "Networked standby" / "Remote start" enabled if you want to
  wake or control it while it is in deep standby
- A free Apple ID is enough to build and install on your own device

### Using the TV keyboard

For most apps:

1. On the TV, open the app's search screen and focus its text field.
2. Tap the keyboard icon in GTV Remote.
3. If the TV's own on-screen keyboard is visible, tap **TV Back** once to hide it.
4. Type on the iPhone and tap **Send to TV**.
5. If that app ignores the IME message, tap **Send as key presses (fallback)**.

For Disney+ and other apps with their own click-a-letter keyboard:

1. Switch the keyboard sheet to **Click letters**.
2. Choose the layout that matches the TV: **A–Z strip** or **A–M / N–Z**.
3. Tap **Reset to A**, then tap letters in your search term. Each tap moves the
   TV highlight and presses OK on that letter.
4. If the highlight drifts, use the arrow buttons and the large letter shown as
   **TV focus** to resynchronise, or enable **Reset first**.

The **Text** mode uses the Android TV remote protocol's IME text message. Neither
mode is a Bluetooth HID keyboard — iOS does not let a normal app pair with a TV
as a Bluetooth keyboard peripheral.

## Build and run

1. Open `GTVRemote.xcodeproj` in Xcode.
2. Select the `GTVRemote` target, open **Signing & Capabilities**, choose your
   **Team** and change the **Bundle Identifier** to something unique
   (the project uses `app.gtvremote.remote`).
3. Pick your iPhone as the run destination and press **Cmd+R**.
4. On the first launch, approve the **Local Network** permission prompt.

Xcode resolves the open-source
[AndroidTVRemoteControl](https://github.com/odyshewroman/AndroidTVRemoteControl)
package through Swift Package Manager on first build. An internet connection is
needed once for that step.

## Free / unpaid deployment (no Developer Program)

You do **not** need the $99/year Apple Developer Program to use this on your own
iPhone.

**If you have a Mac** — the simplest route: open the project, select your free
Apple ID under **Signing & Capabilities → Team**, use automatic signing, plug in
the phone and press Run. A free personal team works, but builds expire after
**7 days** and need reinstalling.

**If you don't have a Mac** — use the free CI workflow:

1. Run **Actions → Build unsigned IPA (free sideloading) → Run workflow**.
2. Download the `GTVRemote-unsigned-IPA` artifact and unzip it.
3. Sign and install it with a free Apple ID:
   - **Sideloadly** (Windows/macOS): add your Apple ID, import the IPA, click
     Start. No paid account required.
   - **AltStore** (Windows/macOS with AltServer): install AltServer, sign in
     with your Apple ID, then install the IPA and refresh it weekly.

**Limits of the free route:** the app expires every 7 days and needs a refresh;
you can only have a few sideloaded apps at once; TestFlight and App Store are
unavailable. Your iPhone and TV still need to be on the same Wi-Fi, and you must
approve the Local Network prompt.

A Linux desktop can't run AltServer/Sideloadly natively — you'll need a
Windows/Mac machine (or VM) for that final install step. Producing the IPA is
free from a public GitHub repo.

## Build a signed IPA with GitHub Actions

If you don't have a Mac, the included workflow builds and signs the app on a
GitHub-hosted macOS runner and gives you an installable `.ipa`.

**You need:**

- This project pushed to a GitHub repository
- An Apple Developer Program membership (paid) for an **Ad Hoc** distribution
  profile, or a development profile from a free personal team (shorter-lived)
- The **UDID of your iPhone** registered in that profile

**Setup:**

1. In [Certificates, Identifiers & Profiles](https://developer.apple.com/account/resources/),
   register your device UDID. You can find it in Xcode's Devices window or in
   macOS Finder when the phone is connected.
2. Create an App ID matching the bundle ID in the Xcode project
   (`app.gtvremote.remote` by default — if you changed it, the App ID and
   profile must match).
3. Create an **Ad Hoc** distribution provisioning profile for that App ID,
   include your device, download it, and keep the `.mobileprovision` file.
4. Create an iOS distribution certificate, install it in the Keychain on a
   Mac, and export it as a `.p12` **including the private key** with a password
   (Keychain Access → right-click the certificate → Export).
5. Base64-encode both files:

   ```sh
   # macOS
   base64 -i signing.p12 | tr -d '\n' > cert.b64
   base64 -i profile.mobileprovision | tr -d '\n' > profile.b64

   # Linux
   base64 -w0 signing.p12 > cert.b64
   base64 -w0 profile.mobileprovision > profile.b64
   ```

6. In your GitHub repo, go to **Settings → Secrets and variables → Actions**
   and add:

   | Secret | Value |
   |---|---|
   | `BUILD_CERTIFICATE_BASE64` | Contents of `cert.b64` |
   | `BUILD_CERTIFICATE_PASSWORD` | Password you used for the `.p12` |
   | `BUILD_PROVISION_PROFILE_BASE64` | Contents of `profile.b64` |

7. Open **Actions → Build signed IPA → Run workflow**. When it finishes,
   download the `GTVRemote-IPA` artifact from the run page.

**Installing the IPA:**

- On macOS: unzip the artifact, connect your iPhone, and drag `GTVRemote.ipa`
  onto Finder (or use Apple Configurator / Xcode's Devices window).
- On Windows/Linux: use a sideloading tool such as Sideloadly and sign with
  your Apple ID.

The workflow reads the team ID, profile name and bundle ID from the
provisioning profile, so there is nothing else to edit. It exports with
`ad-hoc` for a distribution profile or `development` for a development profile.
An ad-hoc build only runs on devices listed in the profile and expires when the
profile does.

## First-time pairing

1. The app lists TVs found on the network. Pick yours, or type its IP address
   (on the TV: *Settings → Network & Internet → your network*) and tap Connect.
2. The TV shows a **6-character hexadecimal code** (digits `0–9` and letters
   `A–F`). Type it into the app and tap Send.
3. Once paired, the certificate is remembered by the TV and future launches
   connect automatically. Use **Disconnect** in the toolbar to stop.

## Project layout

| Path | Purpose |
|---|---|
| `GTVRemote/GTVRemoteApp.swift` | App entry point |
| `GTVRemote/ContentView.swift` | Switches between setup and remote screens |
| `GTVRemote/Services/TVConnection.swift` | Pairing, connection, key injection |
| `GTVRemote/Services/TVDiscovery.swift` | Bonjour/mDNS TV discovery |
| `GTVRemote/Models/RemoteCommand.swift` | Button → Android key code mapping |
| `GTVRemote/Views/RemoteView.swift` | Remote UI (D-pad, volume, media, apps) |
| `GTVRemote/Views/RemoteButton.swift` | Button with tap / press-and-hold handling |
| `GTVRemote/Resources/cert.der`, `cert.p12` | Self-signed client certificate |

## How it works

Google TV devices advertise `_androidtvremote2._tcp` over mDNS and expose two
TLS ports:

- **6467** — pairing. Both sides exchange RSA public keys; the first byte of
  the on-screen code is a checksum over a SHA-256 digest of the two moduli and
  exponents plus the rest of the code.
- **6466** — control. Messages are protobuf with a varint length prefix. Key
  presses are `RemoteKeyInject` messages carrying an Android key code, and app
  shortcuts use `RemoteAppLinkLaunchRequest`.

The heavy lifting (TLS, pairing crypto and protobuf encoding) is done by the
MIT-licensed `AndroidTVRemoteControl` Swift package. This app supplies the UI,
discovery, state handling and certificate assets.

### About the bundled certificate

`cert.der` / `cert.p12` are a freshly generated self-signed client certificate
(PKCS#12 password is empty, valid for 10 years). They are fine for personal
use, but for a distributed app you should generate your own and keep the
private key private:

```sh
openssl req -x509 -newkey rsa:2048 -nodes -sha256 -days 3650 \
  -keyout client.key -out client.pem -subj "/CN=GTV Remote"
openssl x509 -in client.pem -outform DER -out cert.der
openssl pkcs12 -export -inkey client.key -in client.pem \
  -out cert.p12 -name "GTV Remote" \
  -keypbe PBE-SHA1-3DES -certpbe PBE-SHA1-3DES -macalg sha1 -passout pass:
```

Replace the two files in `GTVRemote/Resources/` and keep the empty password in
`TVConnection.swift` (or update it if you choose a password).

## Troubleshooting

- **No TVs found** — guest Wi-Fi, VPNs and some routers block mDNS. Enter the
  TV's IP address manually.
- **"Waiting for TV" forever** — the TV is off, asleep, or on another network.
  Enable networked standby on the TV.
- **"bad certificate" / NWError -9825** — the TV has not registered this app's
  client certificate yet. The app now starts pairing automatically; if it does
  not, tap **Pair with TV again** and enter the new code from the TV.
- **Wrong code** — the code expires; tap Connect again to get a new one. Codes
  are hexadecimal, so `1A2B3C` is valid.
- **Buttons do nothing** — check that the status pill says Connected. Power is
  a toggle on most devices; some sets only wake over HDMI-CEC.
- **Connection drops** — the app does not auto-reconnect after a drop yet; tap
  Connect again (pairing is remembered).

## Credits and license

Protocol implementation:
[AndroidTVRemoteControl](https://github.com/odyshewroman/AndroidTVRemoteControl)
(MIT). Protocol reference:
[Google TV (aka Android TV) Remote Control (v2)](https://github.com/Aymkdn/assistant-freebox-cloud/wiki/Google-TV-(aka-Android-TV)-Remote-Control-(v2)).
This app code is MIT licensed.
