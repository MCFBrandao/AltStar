# AltStar Forever

![Logo](media/logo.png)

A World of Warcraft: Forever addon that shows which character to play before rested XP goes to waste, and puts
character statistics beside the character and inspect windows.

- `/altstar`, or `/alts` for short: your characters, their rested XP and who to play next. Also in the addon menu on the minimap.
- `/altstar stats`: your own statistics
- `/altstar options`: settings, also under Options > AddOns
- `/altstar check`: compares the last rested XP estimate with the game's own value

## Good to know

- A character appears after you log in on it once.
- Rested XP for characters that are offline is an estimate: 5% of a level per 8 hours in a rest area, a quarter of
  that elsewhere, up to 150% of a level. These figures come from player guides.
- The game answers one inspect request about every five seconds, so quick inspects wait their turn.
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

CurseForge needs `## X-Curse-Project-ID` in `AltStar.toc` and the repository secret `CF_API_KEY`.

## License

GPL-3.0
