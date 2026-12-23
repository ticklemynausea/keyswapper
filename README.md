<p align="center">
  <img src="Assets/icon.png" width="160" alt="KeySwapper icon">
</p>

<h1 align="center">KeySwapper</h1>

<p align="center">
  A small macOS menu bar app to remap keys on any keyboard, using only what macOS already provides.
</p>

---

> **Status:** prototype. It works day to day, but expect rough edges.

## Why

Using non-Apple (Windows) keyboards on macOS is a bit of a pain due to the differences between Windows and Apple keyboard layouts. I already had a good mechanical Windows keyboard that I did not want to replace, so I looked for ways to remap keys.

macOS lets you remap modifier keys (Control, Option, Command) in System Settings, but nothing else. Tools like [Karabiner-Elements](https://karabiner-elements.pqrs.org) can do anything, but they work by running a virtual keyboard driver that intercepts every keystroke. For swapping a few pairs of keys, that felt heavy.

[macOS already supports remapping keys natively](https://developer.apple.com/library/archive/technotes/tn2450/_index.html) through `hidutil`, although in a very technical way. KeySwapper started as a shell script around it, and is now an app that makes it easy.

## Features

- **Visual keyboard editor**: click two keys to swap them, or remap one key to another.
- **Per-keyboard mappings**: target all keyboards, or one specific keyboard (matched by vendor and product ID). Mappings for disconnected keyboards are kept.
- **Saved mappings you can toggle**: several can be enabled at once, from the editor or the menu bar. Device-specific mappings take priority over *All Keyboards* ones.
- **Layouts**: English (US), English (UK), Português (PT) and Português (PT, Apple), with keycap legends, plus extra keys (F13–F24, keypad, media) you can add when needed.
- **Aware of your input source**: keys show what they actually type with your macOS input source, not just what is printed on them.
- **Press Keys**: select keys by pressing them on the physical keyboard.
- **Stays applied**: mappings are reapplied when a keyboard reconnects, after sleep and at login.
- **No drivers, nothing in between**: no kernel or driver extension, no virtual keyboard and no event tap.

## Getting started

Requires macOS 13 or later and the Swift toolchain. The Command Line Tools are enough; Xcode is not needed.

```sh
./scripts/build-app.sh                 # builds build/KeySwapper.app and build/KeySwapper.zip
cp -R build/KeySwapper.app /Applications/
open /Applications/KeySwapper.app
```

KeySwapper lives in the menu bar (two keycaps with swap arrows). Opening the app shows the editor window. Grant **Input Monitoring** when the banner asks for it. To start it automatically, enable **Launch at Login** in the menu bar menu; it then starts quietly in the menu bar.

### Signing

The build is universal (Apple Silicon and Intel) and signed with a self-signed certificate, **KeySwapper Local Signing**, which `scripts/make-signing-cert.sh` creates in your login keychain on the first build. Signing every build with the same certificate keeps one app identity, so macOS keeps the Input Monitoring permission across rebuilds and updates; ad-hoc builds lose it every time. Use another identity with `SIGN_IDENTITY="…" ./scripts/build-app.sh` (or `SIGN_IDENTITY=-` for ad hoc).

### Installing on other Macs

Copy `build/KeySwapper.zip` to the other Mac, unzip it into `/Applications` and grant Input Monitoring once. Later builds signed with the same certificate keep that permission.

- Copies made with `scp`, `rsync` or a USB drive open directly.
- Copies that arrive via AirDrop, iCloud Drive or a download are quarantined: open the app once, then click **Open Anyway** in System Settings › Privacy & Security.
- To build on another Mac with the same identity, export **KeySwapper Local Signing** from Keychain Access (My Certificates, as `.p12`) and import it there.

## Using it

1. Click **+** in the sidebar (or choose a template such as *Windows Keyboard (swap ⌘/⌥)*). New mappings start disabled.
2. Choose the **Device** it applies to, the **Keyboard** layout printed on your keys and the input source you are **Typing As**.
3. Edit the keyboard:
   - **Swap Keys**: click two keys and they swap.
   - **Remap One Way**: click a key, then what it should type. While you pick the target, keys show what they type with your input source.
   - **Press Keys…**: instead of clicking, press the keys on the physical keyboard.
   - **Add Key**: add a key that is not drawn (F13–F24, keypad, media, fn) below the keyboard, then use it like any other.
   - Right-click a key to remove its mapping (or to remove an added key).
4. Turn the mapping on with its toggle in the sidebar, the editor or the menu bar.

### Printed keys vs. typed characters

A remap makes a physical key send another key's code; what that code types depends on the input source selected in macOS. KeySwapper keeps the two apart:

- **Keyboard** is what is printed on your keys and decides how the keyboard is drawn.
- **Typing As** is your macOS input source. Keys that type something different from their printed legend get a small orange label, and remapped keys show **→** with what they type now.

For example, on a Portuguese Apple keyboard used with the U.S. input source, remapping the **§ ±** key to type **` ~** shows **§ → `** on that key. Apple ISO keyboards report § with the code PC keyboards use for the key next to Left Shift, which is why there is a separate *Português (PT, Apple)* layout.

## How it works

- Mappings are applied with `/usr/bin/hidutil property --matching '{"VendorID":…,"ProductID":…}' --set '{"UserKeyMapping":[…]}'`, so remapping happens inside macOS's own HID event system.
- Keyboards are discovered by reading the IORegistry, which needs no permission. KeySwapper also subscribes to plug and unplug notifications and to wake from sleep, and reapplies mappings since `hidutil` mappings do not survive reconnecting or rebooting.
- KeySwapper owns the `UserKeyMapping` of every connected keyboard: it sets each keyboard to exactly what is enabled in the app. Device-independent mappings (such as those set by the legacy script without `--device-*`) are left alone; per-device mappings take precedence over them.
- Mappings are saved in `~/Library/Application Support/KeySwapper/profiles.json`.

### Permissions

- **Input Monitoring** appears to be needed for mappings to take effect: without it, mappings set by the app were stored but had no effect (seen on macOS 15). It is also what *Press Keys…* uses to read raw key presses. KeySwapper shows a banner (and a menu bar warning) while it is missing, with buttons to request it or open System Settings, and reapplies mappings once it is granted.
- The permission is tied to the signing certificate: builds signed with the same one keep it (see [Signing](#signing)).

## Project layout

```
Sources/KeySwapper/     SwiftUI + AppKit app (Swift package)
  AppModel.swift         saved mappings, applying them, launch at login
  DeviceMonitor.swift    keyboard discovery and plug/unplug notifications (IOKit)
  MappingApplier.swift   runs hidutil
  KeyDetector.swift      Press Keys (IOHIDManager)
  KeyboardView.swift     keyboard layouts and keycaps
  KeyLegends.swift       printed and typed legends per layout / input source
  MainView.swift         editor window
  MenuBarView.swift      menu bar menu
Assets/                app icon (generated by scripts/make-icon.swift)
scripts/build-app.sh   builds, signs and zips build/KeySwapper.app
scripts/make-signing-cert.sh  creates the local signing certificate
legacy/                the original shell scripts
```

## Legacy scripts

The original command-line version, from when the project was called Keystickr, is kept in `legacy/` and still works on its own:

```sh
./legacy/keystickr.sh --device-rog --make-caps-lock-esc --swap-left-modifier-keys
./legacy/keystickr.sh --get-status
```

`legacy/keystickr-setup.sh` is the per-device setup it was used with. Don't run it alongside the app: both set the same `hidutil` mappings and will overwrite each other.
