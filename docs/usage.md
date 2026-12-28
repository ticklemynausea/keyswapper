# Using KeySwapper

KeySwapper lives in the menu bar (two keycaps with swap arrows). Opening the app shows the editor window; the menu bar menu toggles mappings, reapplies them and enables **Launch at Login**, after which it starts quietly in the menu bar.

## Creating a mapping

1. Click **+** in the sidebar, or choose a template such as *Windows Keyboard (swap ⌘/⌥)*. New mappings start disabled, so you can edit them before they take effect.
2. Choose the **Device** it applies to (*All Keyboards* or one keyboard), the **Physical Layout** printed on your keys and the macOS **Input Source** you type with.
3. Edit the keyboard:
   - **Swap Keys**: click two keys and they swap.
   - **Remap One Way**: click a key, then what it should type. While you pick the target, keys show what they type with your input source.
   - **Press Keys…**: instead of clicking, press the keys on the physical keyboard.
   - **Add Key**: add a key that is not drawn (F13–F24, keypad, media, fn) to **Additional Keys** below the keyboard, then use it like any other.
   - Right-click a key to remove its mapping (or to remove an additional key).

   The **(?)** buttons next to the section titles explain what the keys show.
4. Turn the mapping on with its toggle in the sidebar, the editor or the menu bar.

Several mappings can be enabled at once. When they overlap, mappings for a specific device take priority over *All Keyboards* ones. Mappings for a keyboard that is not connected are kept and apply when it is plugged in.

## Printed keys vs. typed characters

A remap makes a physical key send another key's code; what that code types depends on the input source selected in macOS. KeySwapper keeps the two apart:

- **Physical Layout** is what is printed on your keys and decides how the keyboard is drawn: English (US), English (UK), Português (PT) or Português (PT, Apple).
- **Input Source** is your macOS input source (U.S., British or Portuguese; the current one is marked). Keys that type something different from their printed legend get a small orange label, and remapped keys show **→** with what they type now.

For example, on a Portuguese Apple keyboard used with the U.S. input source, remapping the **§ ±** key to type **` ~** shows **§ → `** on that key.

Apple ISO keyboards report § with the code PC keyboards use for the key next to Left Shift (and the other way round), which is why there is a separate *Português (PT, Apple)* layout.

## Permissions

KeySwapper needs **Input Monitoring** (System Settings › Privacy & Security › Input Monitoring). While it is missing, a banner in the editor and a warning in the menu bar say so, with buttons to request it or open System Settings; mappings are reapplied once it is granted. See [How it works](how-it-works.md#permissions) for details.
