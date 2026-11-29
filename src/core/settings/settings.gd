class_name Settings
extends RefCounted
## The player's options, kept in user://settings.cfg across runs.
##
##   Settings.load_once()            read the file (first call only) and apply it
##   Settings.music / Settings.sfx   volumes, 0 to 100
##   Settings.fullscreen             window mode
##   Settings.travel_speed           how fast days pass on the road: 1, 2 or 4
##   Settings.hints / hints_seen     first-time prompts: on or off, and which were shown
##   Settings.save()                 write the file and apply

const PATH := "user://settings.cfg"
const SPEEDS: Array[int] = [1, 2, 4]

static var music := 80
static var sfx := 80
static var fullscreen := false
## First-time prompts (Hints): on or off, and which ones this player has already seen.
static var hints := true
static var hints_seen := {}
static var travel_speed := 1
static var path := PATH
static var _loaded := false


static func load_once() -> void:
	if _loaded:
		return
	_loaded = true
	var f := ConfigFile.new()
	if f.load(path) == OK:
		music = clampi(int(f.get_value("audio", "music", music)), 0, 100)
		sfx = clampi(int(f.get_value("audio", "sfx", sfx)), 0, 100)
		fullscreen = bool(f.get_value("video", "fullscreen", fullscreen))
		travel_speed = int(f.get_value("game", "travel_speed", travel_speed))
		if not SPEEDS.has(travel_speed):
			travel_speed = 1
		hints = bool(f.get_value("game", "hints", hints))
		var seen: Variant = f.get_value("game", "hints_seen", {})
		hints_seen = seen if seen is Dictionary else {}
	apply()


static func save() -> void:
	var f := ConfigFile.new()
	f.set_value("audio", "music", music)
	f.set_value("audio", "sfx", sfx)
	f.set_value("video", "fullscreen", fullscreen)
	f.set_value("game", "travel_speed", travel_speed)
	f.set_value("game", "hints", hints)
	f.set_value("game", "hints_seen", hints_seen)
	f.save(path)
	apply()


## Forget what was loaded (tests).
static func reset() -> void:
	music = 80
	sfx = 80
	fullscreen = false
	travel_speed = 1
	hints = true
	hints_seen = {}
	_loaded = false


static func next_speed() -> int:
	travel_speed = SPEEDS[(SPEEDS.find(travel_speed) + 1) % SPEEDS.size()]
	return travel_speed


## Volume 0..100 as decibels to add to a sound's own level (0 is silent).
static func db(volume: int) -> float:
	return -80.0 if volume <= 0 else linear_to_db(float(volume) / 100.0)


static func apply() -> void:
	Sound.refresh_volume()
	if DisplayServer.get_name() == "headless":
		return
	var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	var now := DisplayServer.window_get_mode()
	var is_full := now == DisplayServer.WINDOW_MODE_FULLSCREEN or now == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if is_full != fullscreen:
		DisplayServer.window_set_mode(want)
