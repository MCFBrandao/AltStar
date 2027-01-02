# AltStar Forever

![Logo](media/logo.png)

A World of Warcraft: Forever addon that shows which character to play before rested XP goes to waste, and puts
character statistics beside the character and inspect windows.

- `/altstar`, or `/alts` for short: your characters, their rested XP and who to play next. Also in the addon menu on the minimap.
- `/altstar stats`: your own statistics, and what grew since your last visit
- `/altstar levels`: how long each level took and where its XP came from. Click another character in the list to see theirs
- `/altstar options`: settings, also under Options > AddOns
- `/altstar check`: compares the last rested XP estimate with the game's own value

## On an info bar

AltStar is a data broker plugin. In EllesmereUI, open DataBars, add a Broker Plugin block and choose "AltStar" as its
plugin. The block shows who to play next, and the tooltip lists the rested XP of every leveling character. Click it for
your characters, or right-click for the options. Turn off Strip Colors to see class colors. Other bars that show data
broker plugins work too; the library comes with the bar.

## Good to know

- A character appears after you log in on it once. After updating to 0.0.5.0, log in on each one again to correct its rest area and gold.
- Rested XP for characters that are offline is an estimate: 5% of a level per 8 hours in a rest area, a quarter of
  that elsewhere, up to 150% of a level. These figures come from player guides.
- The game answers one inspect request about every five seconds, so quick inspects wait their turn.
- Characters are grouped by ruleset once you have more than one. A character's ruleset is known after you log in on it.
- Level history counts only while the addon is running, so a level you were already in shows "at least".
- "Since" compares with the login before the current one. Logins within 4 hours count as one visit.
- The game shows mail only at a mailbox, so the mail reminder knows what was there when you last opened one.
- Nothing about other players is saved.

## Look and font

The windows match EllesmereUI. If it is installed, it paints them in your theme; you can turn that off under its
third-party addon skins. Text uses the game's font, so a font chosen for all game text in EllesmereUI or Naowh Forever
shows here too. No font is included.

## Install

Copy the addon into `World of Warcraft/_forever_/Interface/AddOns/AltStar` and restart the game.

## Development

`lua5.1 tests/run.lua` checks the logic against an imitation of the game, not against the real one.

To release:

1. Add the changes to the top of `CHANGELOG.md`.
2. Push a tag such as `v0.0.3.0`, or `v0.0.3.0-beta1` for a beta. GitHub Actions packages the addon and publishes it.

The CurseForge upload uses the repository secret `CF_API_KEY`.

## License

GPL-3.0
