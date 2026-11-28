extends SceneTree
## Guardian check by starter: win rate for each starter's team of N at level L (no items).
## Usage: godot --headless --path . --script res://tools/sim/guardian_sim.gd -- crossing=1 sizes=1,2,3 levels=3,4,5,6
const RUNS := 16
const CATCHES := ["thornfang", "acornet", "pebblotter", "sporetoad", "minnowisp", "fawnmoth", "lianetail", "cairnram", "slatebeak", "cragkid"]
var crossing := 1
var sizes := [1, 2, 3, 4]
var levels := [3, 4, 5, 6, 7]

func _team(starter: String, size: int, level: int, s: int) -> Expedition:
	var e := Expedition.new_game(starter, s)
	var rng := RandomNumberGenerator.new()
	rng.seed = s * 31 + size
	var pool := CATCHES.filter(func(id): return id != starter)
	while e.roster.size() < size:
		e.pending_recruit = pool[rng.randi_range(0, pool.size() - 1)]
		pool.erase(e.pending_recruit)
		e.recruit()
	for id in e.roster:
		while e.level(id) < level:
			e.gain_xp(id, Leveling.xp_to_next(e.level(id)) - int(e.xp.get(id, 0)))
		while e.pending_count() > 0:
			e.choose_level_up(0, true)
	# Evolve whoever can, like a player would.
	for i in 3:
		for id in e.roster.duplicate():
			var opts := e.evolve_options(id)
			if not opts.is_empty():
				e.evolve(id, opts[0])
	for id in e.roster:
		e.creature_hp[id] = e.max_hp(id)
	e.set_crossing(crossing)
	return e

func _rate(starter: String, size: int, level: int) -> int:
	var wins := 0
	for s in RUNS:
		var e := _team(starter, size, level, s)
		e.pending_encounter = {"pack": e.guardian_pack(), "scale": CombatData.GUARDIAN_SCALE, "guardian": true}
		var b := e.make_battle(false, s)
		b.run_to_end()
		if b.outcome == Battle.Outcome.VICTORY:
			wins += 1
	return roundi(wins * 100.0 / RUNS)

func _init() -> void:
	Expedition.default_map = "test"
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		match kv[0]:
			"crossing": crossing = int(kv[1])
			"sizes": sizes = Array(kv[1].split(",")).map(func(x): return int(x))
			"levels": levels = Array(kv[1].split(",")).map(func(x): return int(x))
	for starter in Expedition.STARTERS:
		for size in sizes:
			var line := "c%d %s team %d:" % [crossing, starter, size]
			for lv in levels:
				line += "  Lv%d %3d%%" % [lv, _rate(starter, size, lv)]
			print(line)
	quit()
