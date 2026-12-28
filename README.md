<p align="center">
  <img src="Assets/icon.png" width="160" alt="KeySwapper icon">
</p>

<h1 align="center">KeySwapper</h1>

<p align="center">
  A friendly face for macOS's native <code>hidutil</code>: remap keys on any keyboard from a menu bar app.
</p>

<p align="center">
  <img src="Assets/screenshot.png" alt="The KeySwapper editor, mapping Caps Lock to Escape on a drawn keyboard">
</p>

---

## Why

Using non-Apple (Windows) keyboards on macOS is a bit of a pain due to the differences between Windows and Apple keyboard layouts. I already had a good mechanical Windows keyboard that I did not want to replace, so I looked for ways to remap keys.

macOS lets you remap modifier keys (Control, Option, Command) in System Settings, but nothing else. Tools like [Karabiner-Elements](https://karabiner-elements.pqrs.org) can do anything, but they work by running a virtual keyboard driver that intercepts every keystroke. For swapping a few pairs of keys, that felt heavy.

## Just a wrapper over `hidutil`

macOS can [already remap keys natively](https://developer.apple.com/library/archive/technotes/tn2450/_index.html), through a command-line tool that ships with the system:

```sh
hidutil property --matching '{"ProductID":0x340}' \
  --set '{"UserKeyMapping":[{"HIDKeyboardModifierMappingSrc":0x700000039,"HIDKeyboardModifierMappingDst":0x700000029}]}'
```

That makes Caps Lock act as Escape on one keyboard — powerful, but hardly friendly. KeySwapper does nothing more than this: you pick keys on a drawn keyboard, and it runs `hidutil` for you. The remapping itself happens inside macOS's own HID event system; KeySwapper adds no driver, no virtual keyboard and no event tap, and nothing sits between your keyboard and the OS.

## What it does

- **Swap or remap keys** by clicking them on a drawn keyboard, or by pressing them.
- **Per keyboard**: mappings apply to all keyboards or to one specific keyboard, so a Windows mechanical keyboard and a MacBook's built-in one can each get their own.
- **Save and toggle** sets of mappings from the editor or the menu bar.
- **Layout aware**: any macOS keyboard layout, with keys labeled by what is printed on them and by what they actually type with your input source.
- **Stays applied**: `hidutil` mappings are lost when a keyboard reconnects or the Mac restarts; KeySwapper reapplies them automatically.

## Getting started

Build it with the Swift Command Line Tools (no Xcode needed) and open it:

```sh
./scripts/build-app.sh
open build/KeySwapper.app
```

Then grant **Input Monitoring** when the app asks for it.

## Documentation

- [Using KeySwapper](docs/usage.md): creating mappings, the keyboard editor, printed vs. typed keys.
- [Building and installing](docs/building.md): requirements, signing, installing on other Macs.
- [How it works](docs/how-it-works.md): what KeySwapper does with `hidutil`, permissions, project layout and the legacy scripts.

KeySwapper started as a shell script (then called *Keystickr*), which is still available in [`legacy/`](legacy/).
