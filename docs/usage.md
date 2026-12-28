# Using KeySwapper

KeySwapper lives in the menu bar (two keycaps with swap arrows). Opening the app shows the editor window; the menu bar menu toggles mappings, reapplies them and enables **Launch at Login**, after which it starts quietly in the menu bar.

With **Quit After Applying at Login** also on, KeySwapper applies the mappings at login, waits ten seconds for keyboards that connect late (such as Bluetooth ones) and quits. The mappings stay set, but nothing reapplies them when a keyboard reconnects or the Mac wakes from sleep until KeySwapper is opened again. It stays running instead if a mapping could not be applied, Input Monitoring is missing or the editor was opened.

## Creating a mapping

1. Click **+** in the sidebar, or choose a template such as *Windows Keyboard (swap ⌘/⌥)*. New mappings start disabled, so you can edit them before they take effect.
2. Choose the **Device** it applies to (*All Keyboards* or one keyboard) and the **Physical Layout** printed on your keys. Both layout pickers list every keyboard layout in macOS, with the ones enabled in macOS first; type in the search field to find one. The keyboard's shape is set with **ANSI / ISO** and **PC / Apple** above the keys.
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

- **Physical Layout** is the macOS keyboard layout matching what is printed on your keys (for example *Portuguese* or *British – PC*). The shape (**ANSI / ISO**, **PC / Apple**) decides how the keyboard is drawn; picking a layout sets ANSI or ISO to what it is usually sold with.
- **Input Source** follows the input source selected in macOS (marked *current*) and updates when you switch. Pick another layout to preview what keys would type with it; that choice is not saved. Keys that type something different from their printed legend get a small orange label, and remapped keys show **→** with what they type now.

For example, on a Portuguese Apple keyboard used with the U.S. input source, remapping the **§ ±** key to type **` ~** shows **§ → `** on that key.

Apple ISO keyboards report § with the code PC keyboards use for the key next to Left Shift (and the other way round), which is why the **PC / Apple** choice matters on ISO keyboards.

Profiles saved by earlier versions keep their layout: English (US) becomes *U.S.*, English (UK) *British – PC*, and both Portuguese layouts *Portuguese* (macOS has no Portuguese PC layout, so a few keycaps on PC Portuguese keyboards differ).

## Permissions

KeySwapper needs **Input Monitoring** (System Settings › Privacy & Security › Input Monitoring). While it is missing, a banner in the editor and a warning in the menu bar say so, with buttons to request it or open System Settings; mappings are reapplied once it is granted. See [How it works](how-it-works.md#permissions) for details.
