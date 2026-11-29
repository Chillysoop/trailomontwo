extends SceneTree
## Loads every playable scene, lets it run a few frames, and fails if anything is missing.
## Usage: godot --headless --path . --script res://tests/smoke_scenes.gd

const SCENES := [
	"res://scenes/title_screen.tscn",
	"res://scenes/travel_preview.tscn",
	"res://scenes/battle.tscn",
	"res://scenes/expedition.tscn",
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# A throwaway settings file, so the test never touches the player's own options.
	Settings.path = "user://test_smoke_settings.cfg"
	Settings.reset()
	var failures := 0
	for path in SCENES:
		var packed: PackedScene = load(path)
		if packed == null:
			printerr("FAIL could not load ", path)
			failures += 1
			continue
		var node := packed.instantiate()
		root.add_child(node)
		for i in 5:
			await process_frame
		var count := _count(node)
		if count < 5:
			printerr("FAIL %s built only %d nodes" % [path, count])
			failures += 1
		else:
			print("ok %s (%d nodes)" % [path, count])
		node.queue_free()
		await process_frame
	failures += await _battle_scenery_check()
	failures += await _layout_check()
	print("%d scenes, %d failures" % [SCENES.size(), failures])
	quit(1 if failures > 0 else 0)


func _count(n: Node) -> int:
	var total := 1
	for c in n.get_children():
		total += _count(c)
	return total


## A trail battle opens on top of the travel screen. Nothing from the road scenery may still
## draw there, or it covers the teams (the bottom lane sits right above the foreground plants).
func _battle_scenery_check() -> int:
	var exp: Node = load("res://scenes/expedition.tscn").instantiate()
	root.add_child(exp)
	await process_frame
	var c: Expedition = exp.get("crossing")
	c.events_enabled = false
	exp.call("_set_off")
	c.pending_encounter = {"pack": CombatData.PACKS[0], "scale": 1.0, "guardian": false}
	exp.call("_open_battle", false)
	await process_frame
	var battle: Node = exp.get("_battle")
	var bad: Array[String] = []
	for ch in exp.get_children():
		if ch == battle or not (ch is CanvasItem) or not (ch as CanvasItem).visible:
			continue
		if ch is CanvasLayer:
			continue
		bad.append(str(ch.name))
	for ch in exp.get_children():
		if ch is CanvasLayer and (ch as CanvasLayer).visible:
			bad.append(str(ch.name))
	exp.queue_free()
	await process_frame
	if bad.is_empty():
		print("ok battles hide the travel scenery")
		return 0
	printerr("FAIL travel scenery still shows during a battle: ", bad)
	return 1


## Nothing may run off the 640x360 screen or cover the battle lanes, even in the worst case:
## frost and fever showing, level ups waiting, a full team, every guardian's lineup card.
func _layout_check() -> int:
	var bad: Array[String] = []
	var exp: Node = load("res://scenes/expedition.tscn").instantiate()
	root.add_child(exp)
	for i in 5:
		await process_frame
	var c: Expedition = exp.get("crossing")
	c.events_enabled = false
	for id in ["thornfang", "acornet", "cairnram", "frostsnip", "pebblotter"]:
		if not c.roster.has(id) and c.roster.size() < 6:
			c.pending_recruit = id
			c.recruit()
	c.nicknames[c.roster[0]] = "Wwwwwwwwwwwwww"
	c.frost_day = c.day + 33
	c.fever_days = 2
	c.provisions = 188.0
	c.water = 144.0
	c.coins = 1350
	c.day = 47
	for i in 12:
		c.pending_levels.append({"id": c.roster[0], "options": []})
	exp.call("_refresh_hud")
	for i in 3:
		await process_frame
	var bar: Control = (exp.get("_hud") as Control).get_parent().get_parent()
	if bar.position.x + bar.get_combined_minimum_size().x > 636.0:
		bad.append("top bar is %d wide" % bar.get_combined_minimum_size().x)
	var comp := CompanionsScreen.open(exp.get("_ui"), c)
	for i in 3:
		await process_frame
	for ch in comp.get_children():
		if ch is PanelContainer and (ch.position.x + (ch as Control).get_combined_minimum_size().x > 640.0 or ch.position.y + (ch as Control).get_combined_minimum_size().y > 360.0):
			bad.append("Companions panel is %s" % (ch as Control).get_combined_minimum_size())
	comp.queue_free()
	c.pending_levels.clear()
	exp.call("_set_off")
	await process_frame
	# The lineup card must end above the heads of the enemy's top lane.
	var top_lane := float(Formation.LANE_FEET_Y[0]) - 64.0
	for n in range(1, 13):
		c.pending_encounter = {"pack": CombatData.guardian_for(n), "scale": 1.0, "guardian": true}
		exp.call("_halt")
		exp.call("_open_battle", false)
		for i in 4:
			await process_frame
		var b: Node = exp.get("_battle")
		var side: Control = b.get("_side_panel")
		if side.position.y + side.size.y > top_lane:
			bad.append("lineup card for guardian %d ends at %d, over the top lane" % [n, side.position.y + side.size.y])
		c.pending_encounter = {}
		b.emit_signal("finished", [])
		for i in 2:
			await process_frame
		c.state = Expedition.State.TRAVELLING
		(exp.get("_event") as Control).visible = false
	exp.queue_free()
	await process_frame
	if bad.is_empty():
		print("ok nothing runs off screen or over the battle lanes")
		return 0
	for line in bad:
		printerr("FAIL layout: ", line)
	return 1
