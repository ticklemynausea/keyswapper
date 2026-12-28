<p align="center">
  <img src="Assets/icon.png" width="160" alt="KeySwapper icon">
</p>

<h1 align="center">KeySwapper</h1>

<p align="center">
  macOS can already remap any key. KeySwapper makes that easy to set up and keeps it working.
</p>

<p align="center">
  <img src="Assets/screenshot.png" alt="The KeySwapper editor, mapping Caps Lock to Escape on a drawn keyboard">
</p>

---

## The remapping is already in macOS

macOS has [native key remapping](https://developer.apple.com/library/archive/technotes/tn2450/_index.html), through `hidutil`, a command-line tool that ships with the system. Making Caps Lock act as Escape on one keyboard looks like this:

```sh
hidutil property --matching '{"ProductID":0x340}' \
  --set '{"UserKeyMapping":[{"HIDKeyboardModifierMappingSrc":0x700000039,"HIDKeyboardModifierMappingDst":0x700000029}]}'
```

It works well, but it is hard to use: keys are hexadecimal HID usage codes, keyboards are picked by vendor and product IDs, and the mapping disappears as soon as the keyboard reconnects, the Mac sleeps or restarts.

KeySwapper is a front end for `hidutil` that fixes both problems and does nothing else.

## Easy to configure

- **Click keys on a drawn keyboard**, or press them, to swap two keys or remap one.
- **Pick keyboards by name**: mappings apply to all keyboards or to one, so a Windows mechanical keyboard and a MacBook's built-in one can each get their own.
- **See real labels**: keys show what is printed on them and what they type with your input source, for any macOS keyboard layout.
- **Keep sets of mappings** and turn them on and off from the editor or the menu bar.

## Stays applied

- **Reapplied automatically** when a keyboard is plugged in or reconnects, and when the Mac wakes from sleep.
- **Back after a restart** with Launch at Login.
- **Saved** in a plain JSON file, `~/Library/Application Support/KeySwapper/profiles.json`.

## Nothing in between

The remapping itself is done by macOS's own HID event system, exactly as if you had run `hidutil` yourself. KeySwapper adds no driver, no virtual keyboard and no event tap, and nothing sits between your keyboard and the OS. It only runs `hidutil` when something changes, and stays idle the rest of the time.

If you need more than swapping or remapping keys, such as layers, macros or per-app rules, [Karabiner-Elements](https://karabiner-elements.pqrs.org) can do all of that, by intercepting every keystroke with a virtual keyboard driver.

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
