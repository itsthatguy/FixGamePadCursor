# Changelog

## 0.1.3

The cursor stays on an item when you push the stick just after stopping or pressing autorun, and there is a minimap button.

### Fixed

* With the cursor resting on an item or a map pin, pushing the stick could still snap it to the middle of the screen. It happened for a few seconds after you pressed autorun, and for a few seconds after you stopped moving with the stick and right mouse. The cursor now stays where it is.

### Changed

* After autorun, or after letting go of the stick with right mouse held, right mouse still turns your character at once. The game setting behind that now changes only while you hold right mouse, not for the whole few seconds.

### New

* A minimap button opens the settings. Drag it to move it.

## 0.1.2

FixGamePadCursor has its own icon and is on CurseForge.

### New

* The addon shows its own icon in the addons dropdown on the minimap and in the addon list.
* You can now install and update it from CurseForge.

## 0.1.1

The mouse turns you again after you let go of the stick while holding right mouse.

### Fixed

* If you moved with the stick, held left and right mouse together to keep moving and then let go of the stick, the mouse no longer turned your character. It does now, a moment after you let go.

### Changed

* Right mouse keeps turning your character at once for as long as you hold it, not only for the few seconds you set. Pushing the stick again still ends that straight away, so the cursor stays where it is.

## 0.1.0

First release. Moving with an analog keypad stick no longer snaps the mouse cursor to the middle of the screen.

### New

* The cursor stays where it is while you move with the stick of a keypad such as a Razer Tartarus, Azeron or HORI, also while you hover an item, read a tooltip or hold right mouse to look around.
* For a few seconds after you press autorun, right mouse turns your character at once. How long is yours to set: 2, 4, 6 or 10 seconds in the settings, or any length with `/fgc window <seconds>`.
* Settings under Options -> AddOns -> FixGamePadCursor and in the addons dropdown on the minimap. `/fgc` shows the status, `/fgc on` and `/fgc off` switch the fix.
* Your own game setting is put back when you switch the addon off and each time you log out.
