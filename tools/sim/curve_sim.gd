extends SceneTree
## Guardian and risk-2 wild-pack win rate per crossing for random teams of 6 at the level bots reach.
## Args: from=N (first crossing), pm= and gm= (trial multipliers for pack and guardian strength).
const LV := {1: 6, 2: 8, 3: 10, 4: 12, 5: 13, 6: 15, 7: 16, 8: 17, 9: 18, 10: 19, 11: 20, 12: 21}
const N := 24

func _team(crossing: int, s: int) -> Expedition:
	var e := Expedition.new_game(Expedition.STARTERS[s % 3], s)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1000 + s * 17 + crossing
	var pool := Encounters.weighted_pool("Hills", 1).filter(func(id): return Species.rarity(id) != "legendary")
	while e.roster.size() < 6:
		var id := Species.pick_weighted(pool, rng)
		if e.roster.has(id) or Species.stage(id) != 1:
			continue
		e.pending_recruit = id
		e.recruit()
	var lv: int = LV[crossing]
	for id in e.roster.duplicate():
		var cur: String = id
		while e.level(cur) < lv:
			e.gain_xp(cur, Leveling.xp_to_next(e.level(cur)) - int(e.xp.get(cur, 0)))
			var opts := e.evolve_options(cur)
			if not opts.is_empty():
				e.evolve(cur, opts[0])
				cur = opts[0]
	while e.pending_count() > 0:
		var p: Dictionary = e.pending_levels[0]
		var pick := 0
		if p["options"][0]["kind"] == "stat" and int(p["options"][1].get("rarity", 0)) > int(p["options"][0].get("rarity", 0)):
			pick = 1
		e.choose_level_up(pick, false)
	e.haulers.clear()
	for id in e.roster:
		e.creature_hp[id] = e.max_hp(id)
		e.fatigue[id] = 0.0
	e.set_crossing(crossing)
	e.auto_lineup()
	return e

func _init() -> void:
	Expedition.default_map = "test"
	var pm := 1.0
	var gm := 1.0
	var from := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("pm="): pm = float(a.substr(3))
		if a.begins_with("gm="): gm = float(a.substr(3))
		if a.begins_with("from="): from = int(a.substr(5))
	for crossing in range(from, 13):
		var gw := 0
		var pw := 0
		var scale := 0.0
		for s in N:
			var e := _team(crossing, s)
			e.pending_encounter = {"pack": e.guardian_pack(), "scale": CombatData.GUARDIAN_SCALE * gm, "guardian": true}
			scale += e.enemy_scale()
			var b := e.make_battle(false, s)
			b.run_to_end()
			if b.outcome == Battle.Outcome.VICTORY:
				gw += 1
			var r := RandomNumberGenerator.new()
			r.seed = s * 7 + crossing
			var terrain: String = ["Forest", "River", "Swamp", "Mountain", "Snow", "Jungle"][s % 6]
			var pack := Encounters.build(terrain, crossing, 2, r, 6)
			e.pending_encounter = {"pack": pack, "scale": float(CombatData.RISK_SCALE[2]) * pm, "guardian": false}
			var b2 := e.make_battle(false, s)
			b2.run_to_end()
			if b2.outcome == Battle.Outcome.VICTORY:
				pw += 1
		print("c%2d %-12s Lv%2d  guardian win %3d%%   risk-2 wild pack win %3d%%   guardian scale %.2f pm %.2f gm %.2f" % [crossing, CombatData.guardian_for(crossing)["id"], LV[crossing], gw * 100 / N, pw * 100 / N, scale / N, pm, gm])
	quit()
