# Contributing

Small fixes can go straight to a pull request. For something bigger, such as a new weapon, a new area or a change to how a match plays, open an issue first so we can agree on it before you put the hours in.

## Good places to start

- **Your language.** See [Translating](#translating); it takes one text file.
- **Windows and Linux.** The game has only been played by hand on a Mac. Reports of what works and what does not are useful on their own.
- **Bots.** Tell us when one gets stuck, walks into something or does something no player would, with the place on the map.
- **Places.** `src/world/places.gd` dresses the areas of the island and `src/world/rooms.gd` furnishes the houses. Both are lists of small shapes, so a new prop is a few lines.

## Where things are

Almost everything is built in code when the game starts; there is one scene, `main.tscn`, and hardly any asset files.

| Where | Holds |
|---|---|
| `src/town.gd` | The start of everything: the town and the match |
| `src/world/` | The land (`island.gd`, `ground.gd`), what stands in each area and house (`places.gd`, `rooms.gd`), crates and pick-ups (`loot.gd`), the closing circle (`zone.gd`), the shapes all of it is built from (`mesh_kit.gd`) |
| `src/people/` | You (`player.gd`), the bots: how they think and how they look (`bot.gd`, `bot_model.gd`), the practice dummies (`target.gd`) |
| `src/guns/` | The gun in hand (`gun.gd`), every gun's numbers and shape (`weapons.gd`, `gun_model.gd`), bullets in the air (`rounds.gd`), grenades (`blasts.gd`) |
| `src/ui/` | Menus, the display in play, both maps, which key does what (`menu.gd`, `crosshair.gd`, `minimap.gd`, `tacmap.gd`, `keys.gd`) |
| `src/checks/` | The self-test and every other run started with something after `--` |
| `src/sfx.gd`, `sounds/` | Playing sounds, and the sounds |
| `locale/` | What the game says, in every language but English |
| `tools/` | Making the sounds, checking the game, filming it, building it |

`sounds/*.wav` are built by `uv run tools/bake_sounds.py`; change the script, not the files, then run `godot --headless --path . --import`.

## Translating

The code says everything in English, inside `tr("...")`, and `locale/` has a file for each other language. To add one:

1. Copy `locale/ko.po` to your language's code, such as `locale/es.po`, set `Language:` at the top, and fill in every `msgstr`. Keep each `%d`, `%s` and `{name}`.
2. Add the file to `locale/translations` in `project.godot`.
3. Add the language at the end of `LANGUAGES` in `src/ui/menu.gd`, named in its own words.
4. Look at it: `godot --path . -- --menushots --lang=es` saves every menu to `shots/`.

If you add or change words in the code, change them in every file in `locale/` too. The check below says which are missing.

## Checking a change

```bash
tools/check.sh
```

This runs without a window in a few minutes: the words in every language, that every sound is there, the land, the drop from the plane, and one whole match between bots, and it fails on any script error. Set `GODOT` if your Godot is not called `godot`. The same checks run on every pull request.

If you changed how shooting, moving or the menus work, also run the self-test. It opens a window, plays the game by itself for about three minutes and ends with `SELFTEST PASSED`:

```bash
godot --path . -- --selftest
```

If you changed how something looks, put a picture in the pull request. `godot --path . -- --shots` saves views of the whole game to `shots/`, and `--only=area_` after it takes only those whose names start that way. `tools/film.sh` records the film on the README again; its scenes are in `src/checks/film.gd`.

## Making a release

For the maintainer. Set `config/version` in `project.godot`, commit, then tag that commit with the same number and push the tag:

```bash
git tag v0.2.0
git push origin v0.2.0
```

GitHub then checks the game, builds it for Mac, Windows and Linux, starts the Linux and Windows builds without a screen, and publishes a release if all of that passes. `tools/build.sh` makes the same files on your own computer in `build/`. The same work without publishing can be started by hand from the Actions tab.

## Assets

Only add sounds, models or pictures you made yourself or that are CC0, and say in the pull request where they came from.

By contributing you agree that your work is released under the [MIT licence](LICENSE).
