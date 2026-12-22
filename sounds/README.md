# Gunshots and footsteps

Every `.wav` here is built by `uv run tools/bake_sounds.py`; change that script, not the files.
`raw/` holds the recordings it starts from.

- `<gun>_1..n`: the shot itself. `<gun>_tail`: it coming back from open country. `<gun>_room`: the walls of a room.
- `bot_<gun>_*`: the other guns as a bot fires them, the shot and its open-air tail in one file.
- `bot_far`: a bot's gun from far off. `whiz_*`: a round going past the ear.
- `mag_out`, `mag_in`, `rack`, `shell`, `click`: reloads. `plate_on`, `heal`, `plate_break`: armour and medkit. All made in the script.
- `step_<surface>_<walk|run>_*`: footfalls, made in the script, no recording behind them.

## The recordings in `raw/`

Single shots cut from **The Free Firearm Sound Library** ("Prepared SFX Library"), downloaded
2026-12-19 from https://opengameart.org/content/the-free-firearm-sound-library, where it is listed
as **CC0** (public domain; no credit or royalty required). Thanks to its team and backers all the same.

Each file is one shot, mono, 48 kHz, 16-bit, with the recording's own outdoor tail faded out.

| File | Recorded gun | Used for |
|---|---|---|
| rifle_*.wav | AR-15 | Rifle |
| pistol_*.wav | Walther PPQ | Pistol |
| smg_*.wav | Carl Gustav M45 | SMG |
| sniper_*.wav | Savage 10 | Sniper |
| shotgun_*.wav | Mossberg | Shotgun |
| lmg_*.wav | AK-47 | LMG |
| bot_1..3.wav | SKS | a bot's rifle |

The empty `.gdignore` in `raw/` keeps the recordings out of the game. The rest is imported by Godot, uncompressed;
after building sounds again, run `godot --headless --path . --import`.
