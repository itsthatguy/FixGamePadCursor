# FixGamePadCursor

Moving with an analog keypad stick no longer snaps the mouse cursor to the middle of the screen. For the WoW: Forever client (`_forever_`, Interface 16001).

## What it fixes

If you move with the analog stick of a keypad (Razer Tartarus, Azeron, HORI) and
aim with the mouse, the game treats the stick as a gamepad. Whenever the mouse
is still for a moment while the stick is held, the game hands control to the
"gamepad" and the cursor jumps to the middle of the screen. That happens while
you hover an item, read a tooltip or hold right mouse to look around.

The game has one setting for how long it waits before that handover,
`GamePadOverlapMouseMs`. Set long, the cursor stays where it is and the stick
still moves and turns you. The cost of a long delay is that right after you
press autorun, right mouse only turns the camera and not your character.

FixGamePadCursor keeps the delay long. For a few seconds after you press
autorun it makes the delay short while you hold right mouse, so right-mouse
look works straight away. If the stick is still held when you press autorun,
those seconds start a moment after you let go. Pushing the stick again ends
them early.

The same happens when you let go of the stick while right mouse is held, for
example to keep moving with both mouse buttons: the delay goes short a moment
later, so the mouse turns you. It stays short for as long as right mouse is
held.

The delay is never short while the cursor is free. With the cursor resting on
an item or a map pin, pushing the stick leaves it where it is, also right
after autorun.

Your own delay is put back when you switch the addon off and every time you
log out, so removing the addon leaves your settings as they were.

## Use

It works as soon as it is installed. The settings are under Options -> AddOns
-> FixGamePadCursor, behind the minimap button (drag it to move it), in the
addons dropdown on the minimap, and here:

```
/fgc                    status
/fgc on | off           switch the fix
/fgc window <seconds>   how long right mouse turns you at once after autorun or letting go of the stick (default 4)
/fgc watch              print each change of the delay in chat
/fgc config             open the settings panel
```

## Limits

- Autorun is noticed through the game's autorun key binding. If you start
  autorun some other way, the short period doesn't begin; `/fgc watch` prints
  "autorun on" when it does.
- The game refuses to change the setting in some moments of combat. The addon
  tries again when combat ends.
- Tested with a Razer Tartarus V2 Pro. Other analog keypads should behave the
  same, since the game sees them all as gamepads, but have not been tried.

## Install

Install it from
[CurseForge](https://www.curseforge.com/wow/addons/fix-gamepad-cursor), or
download the zip from the Releases page and unpack it into the client's
`Interface/AddOns` folder, so that you end up with
`Interface/AddOns/FixGamePadCursor/FixGamePadCursor.toc`. Then `/reload` or
start the game.

## Development

Run `direnv allow` once; the devenv shell brings `just`, luacheck, stylua,
lua-language-server and Lua 5.1. `just` lists the recipes.

`just refs` fetches Blizzard's Forever UI source and the LuaLS WoW API
annotations into `~/.cache/wow-addon-refs`, shared by every addon, and links
them at `.ref/`. Run it once before anything else; `just refs` again updates
them.

`just check` is the gate: every file the TOC and XML includes name must exist,
luacheck must pass, stylua must have nothing to reformat, and
lua-language-server must find no undefined globals against those references.

`just link` symlinks `FixGamePadCursor/` into the client's `Interface/AddOns`
(set `WOW_FOREVER_DIR` to your client folder), so edits only need a `/reload`.

## Licence

MIT, see `LICENSE`.
