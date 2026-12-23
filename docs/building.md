# Building and installing

## Requirements

- macOS 13 or later.
- The Swift toolchain. The Command Line Tools are enough (`xcode-select --install`); Xcode is not needed.

## Building

```sh
./scripts/build-app.sh
```

This produces:

- `build/KeySwapper.app`: a universal app (Apple Silicon and Intel), signed.
- `build/KeySwapper.zip`: the same app zipped with `ditto`, for copying to other Macs.

Install it by copying the app to `/Applications`:

```sh
cp -R build/KeySwapper.app /Applications/
open /Applications/KeySwapper.app
```

Copy it to `/Applications` before enabling **Launch at Login**.

## Signing

macOS ties the Input Monitoring permission to the app's code signature. Ad-hoc signed builds get a new identity on every build, so the permission would be lost after each rebuild.

To avoid that, `build-app.sh` signs with a self-signed certificate, **KeySwapper Local Signing**, which `scripts/make-signing-cert.sh` creates in your login keychain the first time (valid for 10 years, free, removable in Keychain Access). Every build signed with it keeps the same identity, so the permission survives rebuilds and updates.

To sign with another identity (for example a Developer ID certificate):

```sh
SIGN_IDENTITY="Developer ID Application: …" ./scripts/build-app.sh
SIGN_IDENTITY=- ./scripts/build-app.sh     # ad hoc
```

If macOS asks whether `codesign` may use the key in your keychain, choose **Always Allow**.

## Installing on other Macs

Copy `build/KeySwapper.zip` to the other Mac, unzip it into `/Applications` and grant Input Monitoring once. Later builds signed with the same certificate keep that permission.

- Copies made with `scp`, `rsync` or a USB drive open directly.
- Copies that arrive via AirDrop, iCloud Drive or a download are quarantined: open the app once, then click **Open Anyway** in System Settings › Privacy & Security.
- To build on another Mac with the same identity, export **KeySwapper Local Signing** from Keychain Access (My Certificates, as `.p12`) and import it there.

The self-signed certificate is only trusted for your own use: on other people's Macs, Gatekeeper still warns about the app. Distributing it without warnings needs an Apple Developer ID and notarization.

## App icon

The icon is drawn by `scripts/make-icon.swift`, which writes `Assets/AppIcon.icns` and `Assets/icon.png`:

```sh
swift scripts/make-icon.swift
```

The menu bar icon is drawn in code (`Sources/KeySwapper/MenuBarIcon.swift`).
