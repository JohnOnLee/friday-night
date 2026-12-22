# Friday Night

A single-player battle royale: you and 50 bots on one island, any time you feel like a match. You drop from a plane by day, and the last circle closes at night.

![The town plaza at dusk, with an open crate and guns on the ground](docs/plaza_dusk.jpg)

| | | |
|---|---|---|
| ![The hilltop fort by day](docs/area_fort_day.jpg) | ![The farm at dusk](docs/area_farm_dusk.jpg) | ![A grenade going off in the town at night](docs/nade_blast_night.jpg) |

- A match of 10, 15 or 20 minutes, at three difficulty levels.
- Six guns, a knife and grenades. Bullets take time to arrive and fall on the way.
- Some guns turn up already modified, with a sight, a grip or a bigger magazine.
- Bots loot, take cover, climb through windows, throw grenades and run from yours.
- An island with a town, a fort, a harbour, an airstrip, a farm, a resort and more. Most houses can be entered.

The game's text is in Korean for now. The controls are below, and an English version is one of the most useful things you could add.

## Play

There is no download to install yet; the game runs from its source.

1. Install [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/), the standard version.
2. Get the code and prepare it once:

   ```bash
   git clone https://github.com/JohnOnLee/friday-night.git
   cd friday-night
   godot --headless --path . --import
   ```

3. Start it:

   ```bash
   godot --path .
   ```

`godot` is the Godot program; on a Mac that is `/Applications/Godot.app/Contents/MacOS/Godot`. It has only been played on a Mac with Apple silicon so far.

The first item in the menu, 시작, starts a match.

| Key | Does | Key | Does |
|---|---|---|---|
| W A S D | Move | 1, 2, 3 | First gun, second gun, knife |
| Shift | Sprint, hold breath when aiming | R | Reload |
| Space | Jump, climb over, open the parachute | V | Melee |
| C, Ctrl | Crouch or slide, crouch while held | E | Hold to aim a grenade, let go to throw |
| Left, right mouse | Fire, aim | 4, Q | Put on an armour plate, use a medkit |
| F | Open a crate, pick up a gun | Tab, M | Map while held, map on and off |

Keys can be changed under 조작법 in the menu.

## Contribute

Contributions are welcome: code, sounds, places on the island, translations, bug reports from a real match. [CONTRIBUTING.md](CONTRIBUTING.md) says where things are and how to check a change.

## Credits and licence

The code is under the [MIT licence](LICENSE). Most of it was written with Claude Code.

- The cars are from [KayKit City Builder Bits](https://kaylousberg.itch.io/city-builder-bits) by Kay Lousberg, CC0.
- The gunshots start from recordings in [The Free Firearm Sound Library](https://opengameart.org/content/the-free-firearm-sound-library), CC0. [sounds/README.md](sounds/README.md) says which gun is which.
- Everything else, models, buildings and the other sounds, is made in code in this repository.
