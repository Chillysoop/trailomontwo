extends TestCase
## Bugs found in the deep playtest (Nov 28): each test pins one fix.


func test_level_up_health_does_not_wake_a_knocked_out_trailomon() -> void:
	var e := Expedition.new_default(5)
	var id: String = e.roster[0]
	e.creature_hp[id] = 0.0
	e.pending_levels = [{"id": id, "options": [{"kind": "stat", "stat": "hp", "amount": 40.0, "rarity": 0}, {"kind": "stat", "stat": "atk", "amount": 1.0, "rarity": 0}]}]
	var before := e.max_hp(id)
	e.choose_level_up(0)
	check_eq(float(e.creature_hp[id]), 0.0, "still knocked out")
	check(not e.conscious(id), "can't fight")
	check_near(e.max_hp(id), before + 40.0, 0.01, "max health still grew")


func test_level_up_health_still_heals_the_healthy() -> void:
	var e := Expedition.new_default(5)
	var id: String = e.roster[0]
	e.creature_hp[id] = 100.0
	e.pending_levels = [{"id": id, "options": [{"kind": "stat", "stat": "hp", "amount": 40.0, "rarity": 0}, {"kind": "stat", "stat": "atk", "amount": 1.0, "rarity": 0}]}]
	e.choose_level_up(0)
	check_eq(float(e.creature_hp[id]), 140.0)


func test_dust_does_not_wake_a_knocked_out_trailomon() -> void:
	var e := Expedition.new_default(5)
	var id: String = e.roster[0]
	e.creature_hp[id] = 0.0
	e.light_dust = 3
	check(e.use_dust(id, "light", "hp") != "", "dust was used")
	check_eq(float(e.creature_hp[id]), 0.0, "still knocked out")


func test_event_recruits_follow_rarity() -> void:
	var e := Expedition.new_default(5)
	e.crossing_no = 3
	var wild := e.wild_for("Forest")
	var rare_share := 0.0
	var total := 0.0
	for id in wild:
		var w := float(Species.RARITIES[Species.rarity(id)]["weight"])
		total += w
		if Species.rarity(id) != "common":
			rare_share += w
	if wild.is_empty() or rare_share == 0.0 or rare_share == total:
		return
	var uniform := 0.0
	for id in wild:
		if Species.rarity(id) != "common":
			uniform += 1.0
	uniform /= float(wild.size())
	var hits := 0
	var rolls := 1500
	for i in rolls:
		e.pending_recruit = ""
		e.apply_fx({"recruit": true}, "", "Forest")
		if e.pending_recruit != "" and Species.rarity(e.pending_recruit) != "common":
			hits += 1
	var seen := float(hits) / float(rolls)
	var want := rare_share / total
	check(absf(seen - want) < absf(seen - uniform), "uncommon finds follow rarity weights: saw %.2f, weighted %.2f, even odds %.2f" % [seen, want, uniform])


func test_evolving_keeps_the_ailment_and_the_lead() -> void:
	var e := Expedition.new_default(5)
	var id: String = e.roster[0]
	var to := ""
	for s in Species.DATA:
		if not e.roster.has(s) and not e.stored.has(s) and not Species.is_boss(s):
			to = s
			break
	var old: Dictionary = Species.DATA[id]
	var entry := old.duplicate(true)
	entry["evolves_to"] = to
	entry["evolve_level"] = 1
	Species.DATA[id] = entry
	e.catch_ailment("", id)
	e.lead = id
	var line := e.evolve(id, to)
	Species.DATA[id] = old
	check(line != "", "evolved")
	check(e.ailments.has(to), "the new form is still sick")
	check(not e.ailments.has(id), "no stale ailment under the old form")
	check_eq(e.lead, to, "still the lead companion")


func test_victory_loot_respects_the_wagon_limit() -> void:
	var e := Expedition.new_default(5)
	e.provisions += e.room_for("food", 9999.0)
	check(e.free_space() < 0.01, "wagon is full")
	var food := e.provisions
	var water := e.water
	e.pending_encounter = {"pack": CombatData.PACKS[0], "scale": 0.2, "guardian": false}
	var lines := e.auto_fight()
	if not "\n".join(lines).contains("Victory"):
		return
	check(e.provisions <= food + 0.01, "no food squeezed into a full wagon")
	check(e.water <= water + 0.01, "no water squeezed into a full wagon")


func test_dust_weather_tips_read_cleanly() -> void:
	for id in ["ashfall", "shimmer"]:
		var tip := TrailLife.weather_tip(id)
		check(not tip.contains("{i:}"), "%s has no blank icon" % id)
		check(not tip.contains("+-"), "%s has no '+-'" % id)
		check(not tip.contains("Trailomon help better"), "%s favours no habitat" % id)
	check(TrailLife.weather_tip("rain").contains("River Trailomon help better"), "ordinary weather still names its habitat")


func test_guide_says_either_supply_ends_the_crossing() -> void:
	var src := FileAccess.get_file_as_string("res://src/ui/guide_screen.gd")
	check(not src.contains("If both run out"), "food OR water running out ends the crossing")
