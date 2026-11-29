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
	var rolls := 200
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


# ---------- cargo, coins and pace matter ----------

func test_cargo_counts_in_the_arrival_score() -> void:
	var e := Expedition.new_default(5)
	e.state = Expedition.State.ARRIVED
	var with_cargo: int = e.arrival_score()["total"]
	var worth := e.cargo_value()
	check(worth > 0, "the default caravan carries cargo")
	e.cargo.clear()
	var without: int = e.arrival_score()["total"]
	check_eq(with_cargo - without, roundi(float(worth) / Expedition.CARGO_SCORE_DIV), "dropped cargo costs score")


func test_cargo_pay_is_worth_carrying() -> void:
	var e := Expedition.new_default(5)
	check(e.cargo_pay(e.cargo_value()) >= 40, "a full delivery pays a real share of a purse (%d)" % e.cargo_pay(e.cargo_value()))
	check(Outfitter.GRUBSTAKE + e.cargo_pay(e.cargo_value()) > Expedition.WORLD_START_COINS + Outfitter.PURSE, "delivering beats arriving broke")


## Over a whole road, each pace gives something up: hard is quicker but rougher on the wagon,
## easy is slower but gentler. (Hard used to be quicker AND gentler.)
func test_each_pace_is_a_trade() -> void:
	var total := {}
	for id in TrailLife.PACE_ORDER:
		var p := TrailLife.pace(id)
		var days := 1.0 / float(p["speed"])
		total[id] = {"days": days, "wear": float(p["wear"]) * days, "tired": float(p["fatigue"]) * days}
	check(total["hard"]["days"] < total["steady"]["days"] and total["steady"]["days"] < total["easy"]["days"], "hard is quickest, easy slowest")
	check(total["hard"]["wear"] > total["steady"]["wear"] * 1.1, "hard pace wears the wagon more over the road")
	check(total["easy"]["wear"] < total["steady"]["wear"] * 0.9, "easy pace saves the wagon over the road")
	check(total["hard"]["tired"] > total["steady"]["tired"] and total["easy"]["tired"] < total["steady"]["tired"], "tiredness follows the pace")
	check(int(TrailLife.pace("hard")["health"]) < 0 and int(TrailLife.pace("easy")["health"]) > 0, "hard wears the traveller down, easy lets them recover")


func test_catching_without_a_lure_keeps_the_lure() -> void:
	var e := Expedition.new_default(5)
	e.lures = 2
	e.pending_recruit = "thornfang" if not (e.roster.has("thornfang") or e.stored.has("thornfang")) else "lianetail"
	var id := e.pending_recruit
	check(e.catch_chance(id, false) < e.catch_chance(id), "a lure still helps when used")
	e.try_catch(false)
	check_eq(e.lures, 2, "no lure spent")
	e.pending_recruit = id if not (e.roster.has(id) or e.stored.has(id)) else ""
	if e.pending_recruit != "":
		e.try_catch()
		check_eq(e.lures, 1, "the default try uses one")


func test_every_failure_comes_with_advice() -> void:
	var e := Expedition.new_default(5)
	var seen := {}
	for reason in ["Your traveller ran out of food and water.", "Your traveller ran out of water.", "Your traveller ran out of food.",
			"Your traveller couldn't go on.", "The wagon fell apart on the trail.", "The wagon fell apart during repairs.", "The wagon was torn apart in battle."]:
		e.fail_reason = reason
		var hint := e.fail_hint()
		check(hint.begins_with("Next time: "), reason)
		seen[hint] = true
	check(seen.size() >= 6, "different failures get different advice")


func test_a_fight_can_be_given_up() -> void:
	var e := Expedition.new_default(5)
	e.pending_encounter = {"pack": CombatData.guardian_for(1), "scale": 1.0, "guardian": true}
	var b := e.make_battle()
	b.step()
	b.concede()
	check_eq(b.outcome, Battle.Outcome.DEFEAT, "giving up is a defeat")


# ---------- haulers ----------

func test_tired_haulers_show_what_it_costs_them() -> void:
	var e := Expedition.new_default(5)
	var id: String = e.roster[0]
	e.fatigue[id] = 0.0
	check_eq(e.tired_penalty(id), 0.0)
	e.fatigue[id] = 100.0
	check_near(e.tired_penalty(id), Battle.FATIGUE_PENALTY, 0.0001, "the same share the battle takes off")


func test_the_harness_choice_carries_to_the_next_crossing() -> void:
	var e := Expedition.new_default(5)
	var hauler := ""
	for id in e.roster:
		if e.can_haul(id) and e.haulers.has(id):
			hauler = id
			break
	if hauler == "":
		return
	check(not e.harness_chosen, "nothing chosen yet")
	var auto := SaveGame.next_crossing(SaveGame.caravan(e), 2)
	check(auto.haulers.size() > 0, "until the player chooses, haulers are harnessed for them")
	e.toggle_hauler(hauler)
	check(e.harness_chosen, "unhitching by hand is a choice")
	var kept := e.haulers.duplicate()
	var n := SaveGame.next_crossing(SaveGame.caravan(e), 2)
	check(not n.haulers.has(hauler), "the one you unhitched stays unhitched")
	check_eq(n.haulers.size(), kept.size(), "and the rest stay in harness")
	n.pending_recruit = ""
	for s in Species.DATA:
		if not n.roster.has(s) and not n.stored.has(s) and not Species.is_boss(s) and n.can_haul(s):
			n.pending_recruit = s
			break
	if n.pending_recruit != "" and n.roster.size() < Expedition.TEAM_MAX:
		var who := n.pending_recruit
		n.recruit()
		check(not n.haulers.has(who), "newcomers aren't harnessed behind your back")


func test_wild_packs_grow_more_slowly_than_guardians() -> void:
	var e := Expedition.new_game("mossmole", 3)
	e.fresh_start = false
	e.set_crossing(3)
	check_eq(e.wild_ease(), 1.0, "early wild packs are at full strength")
	e.set_crossing(9)
	check_eq(e.wild_ease(), Expedition.WILD_EASE_MIN, "late wild packs are eased")
	e.pending_encounter = {"pack": e.guardian_pack(), "scale": 1.0, "guardian": true}
	var guardian := e.enemy_scale()
	e.pending_encounter = {"pack": e.guardian_pack(), "scale": 1.0, "guardian": false}
	check(e.enemy_scale() < guardian, "a wild pack is weaker than a guardian of the same base strength")
	var last := 1.0
	for c in range(1, 13):
		e.set_crossing(c)
		check(e.wild_ease() <= last, "the easing never reverses (crossing %d)" % c)
		last = e.wild_ease()
