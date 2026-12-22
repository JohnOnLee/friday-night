extends RefCounted
## Every gun's settings in one place. Recoil is light on purpose and set per gun: the hit is
## what should carry the feel. Each gun has a character of its own:
##   Rifle    the all-rounder: steady climb, holds its damage at range, slow to reload.
##   Pistol   the quick one: out in an instant, reloads in a second, snaps up and settles at once.
##   SMG      the close one: fastest fire, tight from the hip, shakes sideways, weak far away.
##   Knife    the silent one: always carried, two hits, bots do not hear it, and you run fastest with it out.
##   Sniper   the heavy one: one big shot, a hard kick, a slow bolt, slow to raise and to reload.
##   Shotgun  the room one: eight pellets a shot, deadly inside ten metres and nearly nothing past twenty.
##   LMG      the long one: 75 rounds and rifle damage, but slow to raise, to aim, to walk with and to reload.
##
## rpm: rounds per minute. reload / draw: seconds to reload, and to bring the gun up after a switch.
## kick / kick_side: degrees the view climbs per shot, and the most it wanders sideways.
## recover: degrees per second the view settles back once the kick is spent.
## path / path_loop / first: the recoil a held trigger draws. `path` is how far sideways each shot of a
## burst goes, as a share of kick_side, so the pull is the same every time and can be learned; past its
## end it repeats from `path_loop`. A little chance is added on top. `first` multiplies the climb of the
## first shots, fading out over four, so a burst starts with a jump and then settles into its climb.
## sprint_fire: seconds after a sprint before the gun can fire; half as long again after a tactical sprint.
## sway: degrees the sight drifts while aiming. Holding Shift steadies a scope for a few seconds.
## tilt: how hard the gun model rocks back per shot, against the rifle's 1.0.
## spread / bloom / spread_max: degrees of inaccuracy at rest, added per shot, and the ceiling.
## punch: metres the gun model jumps back per shot. It moves the model only, never the view.
## head: damage multiplier for a head hit.
## falloff: [metres where damage starts to drop, metres where it stops dropping, what is left]. None: full damage at any range.
## zoom / ads_time / aim_spread: magnification while aiming (right mouse), seconds to bring the
## sight up, and what the spread is multiplied by once it is up.
## move / aim_move: walking speed with the gun in hand, and while aiming, against the normal 1.0.
## scope: aiming shows a scope's round window instead of the gun.
## pellets: balls per shot; `damage` is for each one.
## loud: decibels the shot is played at. The files are all equally loud, so this alone sets a pistol under a sniper.
## v: metres a second its round leaves at. Rounds fly and fall (rounds.gd), so a running target far off has to
## be led: a sniper's by about a metre at 200 m, a pistol's by as much at 70.
## trace: how a round looks in the air: [metres wide, metres of bright streak, how strong a wake it leaves, seconds
## that wake hangs].
## melee / reach: a blade, not a gun: no rounds, no aiming, and it only lands within `reach` metres.

## What a hit on an arm or a leg is multiplied by, for every gun. A head hit uses the gun's own `head`.
const LIMB := 0.7
## The gun a round starts with, and the spare rounds that come with it.
const START := 1
const START_RESERVE := 24
## The blade is always carried, on its own key, and is not found in crates.
const KNIFE := 4

const LIST := [
	{
		"name": "Rifle", "shape": "rifle", "v": 640.0, "trace": [0.03, 11.0, 0.4, 0.35], "loud": -5.5, "auto": true, "rpm": 600.0, "damage": 27.0, "head": 1.8, "mag": 30, "reload": 2.1, "draw": 0.3,
		"kick": 0.42, "kick_side": 0.2, "recover": 6.0, "spread": 0.25, "bloom": 0.22, "spread_max": 1.6, "punch": 0.04,
		"falloff": [45.0, 90.0, 0.75],
		"zoom": 2.0, "ads_time": 0.24, "aim_spread": 0.15, "move": 0.96, "aim_move": 0.55,
		"path": [0.0, 0.0, 0.1, 0.25, 0.5, 0.7, 0.8, 0.6, 0.3, -0.1, -0.5, -0.8, -0.7, -0.4, 0.0, 0.4], "path_loop": 6, "first": 1.5, "sprint_fire": 0.2, "sway": 0.05, "tilt": 1.0,
		"sound": {"length": 0.32, "thump": 95.0, "crack": 0.55},
	},
	{
		"name": "Pistol", "shape": "pistol", "v": 340.0, "trace": [0.024, 6.0, 0.25, 0.22], "loud": -7.5, "auto": false, "rpm": 400.0, "damage": 34.0, "head": 2.0, "mag": 12, "reload": 1.0, "draw": 0.14,
		"kick": 0.95, "kick_side": 0.15, "recover": 14.0, "spread": 0.3, "bloom": 0.5, "spread_max": 2.4, "punch": 0.06,
		"falloff": [18.0, 40.0, 0.5],
		"zoom": 1.3, "ads_time": 0.11, "aim_spread": 0.35, "move": 1.05, "aim_move": 0.92,
		"path": [0.0, 0.4, -0.3, 0.5, -0.5], "path_loop": 1, "first": 1.0, "sprint_fire": 0.09, "sway": 0.04, "tilt": 2.2,
		"sound": {"length": 0.24, "thump": 140.0, "crack": 0.75},
	},
	{
		"name": "SMG", "shape": "smg", "v": 400.0, "trace": [0.022, 6.0, 0.22, 0.22], "loud": -8.0, "auto": true, "rpm": 1000.0, "damage": 16.0, "head": 1.5, "mag": 36, "reload": 1.5, "draw": 0.2,
		"kick": 0.2, "kick_side": 0.34, "recover": 9.0, "spread": 0.35, "bloom": 0.1, "spread_max": 1.6, "punch": 0.024,
		"falloff": [16.0, 38.0, 0.5],
		"zoom": 1.3, "ads_time": 0.15, "aim_spread": 0.5, "move": 1.02, "aim_move": 0.86,
		"path": [0.0, 0.5, -0.4, 0.7, -0.6, 0.4, -0.8, 0.6, -0.3, 0.8, -0.7, 0.3], "path_loop": 1, "first": 1.2, "sprint_fire": 0.11, "sway": 0.06, "tilt": 0.8,
		"sound": {"length": 0.20, "thump": 125.0, "crack": 0.68},
	},
	{
		"name": "Sniper", "shape": "sniper", "v": 780.0, "trace": [0.045, 24.0, 0.85, 1.5], "loud": -1.0, "auto": false, "rpm": 42.0, "damage": 80.0, "head": 2.5, "mag": 5, "reload": 3.2, "draw": 0.45,
		"kick": 2.6, "kick_side": 0.4, "recover": 4.0, "spread": 4.0, "bloom": 0.0, "spread_max": 4.0, "punch": 0.1,
		"zoom": 6.0, "ads_time": 0.46, "aim_spread": 0.0, "scope": true, "move": 0.86, "aim_move": 0.35,
		"path": [0.6], "path_loop": 0, "first": 1.0, "sprint_fire": 0.32, "sway": 0.42, "tilt": 2.6,
		"sound": {"length": 0.55, "thump": 70.0, "crack": 0.45},
	},
	{
		"name": "Knife", "shape": "knife", "melee": true, "reach": 2.3, "auto": true, "rpm": 130.0, "damage": 55.0, "head": 1.0, "mag": 1, "reload": 0.0, "draw": 0.12,
		"kick": 0.0, "kick_side": 0.0, "recover": 10.0, "spread": 0.0, "bloom": 0.0, "spread_max": 0.0, "punch": 0.0,
		"zoom": 1.0, "ads_time": 0.1, "aim_spread": 1.0, "move": 1.12, "aim_move": 1.12,
		"path": [0.0], "path_loop": 0, "first": 1.0, "sprint_fire": 0.05, "sway": 0.0, "tilt": 0.0,
		"sound": {"length": 0.1, "thump": 100.0, "crack": 0.5},
	},
	{
		"name": "Shotgun", "shape": "shotgun", "v": 360.0, "trace": [0.015, 3.5, 0.12, 0.16], "loud": -2.0, "auto": false, "rpm": 72.0, "damage": 13.0, "pellets": 8, "head": 1.25, "mag": 6, "reload": 2.7, "draw": 0.32,
		"kick": 2.3, "kick_side": 0.5, "recover": 9.0, "spread": 3.2, "bloom": 0.0, "spread_max": 3.2, "punch": 0.09,
		"falloff": [8.0, 22.0, 0.25],
		"zoom": 1.2, "ads_time": 0.2, "aim_spread": 0.75, "move": 0.98, "aim_move": 0.8,
		"path": [0.3], "path_loop": 0, "first": 1.0, "sprint_fire": 0.16, "sway": 0.05, "tilt": 2.4,
		"sound": {"length": 0.42, "thump": 62.0, "crack": 0.5},
	},
	{
		"name": "LMG", "shape": "lmg", "v": 680.0, "trace": [0.034, 12.0, 0.42, 0.35], "loud": -4.5, "auto": true, "rpm": 720.0, "damage": 26.0, "head": 1.6, "mag": 75, "reload": 4.6, "draw": 0.5,
		"kick": 0.36, "kick_side": 0.26, "recover": 5.0, "spread": 0.5, "bloom": 0.12, "spread_max": 2.0, "punch": 0.05,
		"falloff": [50.0, 100.0, 0.8],
		"zoom": 2.0, "ads_time": 0.38, "aim_spread": 0.2, "move": 0.88, "aim_move": 0.45,
		"path": [0.0, -0.1, -0.3, -0.5, -0.6, -0.5, -0.2, 0.1, 0.4, 0.6, 0.7, 0.5, 0.2, -0.1, -0.4, -0.6, -0.4, 0.0, 0.3, 0.5], "path_loop": 4, "first": 1.3, "sprint_fire": 0.3, "sway": 0.07, "tilt": 1.2,
		"sound": {"length": 0.36, "thump": 82.0, "crack": 0.5},
	},
]

## Guns lie about already modified, as Warzone's do, with some of these on them; the parts are
## never loose and cannot be moved from gun to gun. Each goes in one slot and fits some guns only. What it does is
## in `tuned` below; every one of them costs a little of something else.
const PARTS := [
	{"slot": "optic", "look": "dot", "name": "dot sight", "short": "Dot", "fits": ["pistol", "smg", "shotgun"]},
	{"slot": "optic", "look": "x4", "name": "4x scope", "short": "4x", "fits": ["rifle", "smg", "lmg"]},
	{"slot": "grip", "look": "grip", "name": "vertical grip", "short": "Grip", "fits": ["rifle", "smg", "lmg"]},
	{"slot": "mag", "look": "mag", "name": "big magazine", "short": "Big mag", "fits": ["rifle", "pistol", "smg", "sniper", "shotgun", "lmg"]},
]
const BIG_MAGS := {"rifle": 45, "pistol": 20, "smg": 54, "sniper": 8, "shotgun": 9, "lmg": 110}


## Gun `i` with `parts` on it: {slot: place in PARTS}. Without any it is the list's own entry.
static func tuned(i: int, parts: Dictionary) -> Dictionary:
	if parts.is_empty():
		return LIST[i]
	var s: Dictionary = LIST[i].duplicate()
	for slot: String in parts:
		match PARTS[parts[slot]]["look"]:
			"dot":  # up sooner, a little nearer, and it groups tighter
				s["zoom"] = float(s["zoom"]) * 1.2
				s["ads_time"] = float(s["ads_time"]) * 0.85
				s["aim_spread"] = float(s["aim_spread"]) * 0.7
				s["dot"] = true
			"x4":  # reaches far, but is slow to bring up, drifts, and shows nothing to the sides
				s["zoom"] = 4.0
				s["ads_time"] = float(s["ads_time"]) * 1.3
				s["aim_spread"] = float(s["aim_spread"]) * 0.6
				s["sway"] = 0.2
				s["scope"] = true
				s["reticle"] = "x4"
			"grip":  # holds the climb down, at the cost of a slower aim
				s["kick"] = float(s["kick"]) * 0.7
				s["kick_side"] = float(s["kick_side"]) * 0.65
				s["bloom"] = float(s["bloom"]) * 0.8
				s["ads_time"] = float(s["ads_time"]) * 1.08
			"mag":  # half as many again, slower to change and a little heavier
				s["mag"] = BIG_MAGS[s["shape"]]
				s["reload"] = float(s["reload"]) * 1.15
				s["move"] = float(s["move"]) * 0.98
	return s


## The parts of a gun modified at random: one or more of the slots it has, as {slot: place in PARTS}.
static func any_parts(i: int) -> Dictionary:
	var parts := {}
	while parts.is_empty():
		for p in PARTS.size():
			if LIST[i]["shape"] in PARTS[p]["fits"] and randf() < 0.5:
				parts[PARTS[p]["slot"]] = p
	return parts


## What to call it, and what is on it: "Custom Rifle", "4x · Grip".
static func title(i: int, parts: Dictionary) -> String:
	var name := str(TranslationServer.translate(LIST[i]["name"]))
	return str(TranslationServer.translate("Custom %s")) % name if not parts.is_empty() else name


static func listed(parts: Dictionary) -> String:
	return "  ·  ".join(parts.values().map(func(p: int) -> String: return str(TranslationServer.translate(PARTS[p]["short"]))))


## What is left of a round's damage after `metres`.
static func left_at(spec: Dictionary, metres: float) -> float:
	if not spec.has("falloff"):
		return 1.0
	var f: Array = spec["falloff"]
	return remap(clampf(metres, f[0], f[1]), f[0], f[1], 1.0, f[2])
