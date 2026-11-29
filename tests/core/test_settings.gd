extends TestCase
## The options file: volumes, fullscreen and travel speed survive a restart.


func test_settings_round_trip() -> void:
	Settings.reset()
	Settings.path = "user://test_settings.cfg"
	Settings.music = 35
	Settings.sfx = 0
	Settings.travel_speed = 4
	Settings.save()
	Settings.reset()
	Settings.load_once()
	check_eq(Settings.music, 35)
	check_eq(Settings.sfx, 0)
	check_eq(Settings.travel_speed, 4)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_settings.cfg"))
	Settings.reset()
	Settings.path = Settings.PATH


func test_travel_speed_cycles() -> void:
	Settings.reset()
	Settings._loaded = true
	check_eq(Settings.next_speed(), 2)
	check_eq(Settings.next_speed(), 4)
	check_eq(Settings.next_speed(), 1)
	Settings.reset()


func test_volume_in_decibels() -> void:
	check_eq(Settings.db(0), -80.0, "0 is silent")
	check_near(Settings.db(100), 0.0, 0.001, "100 leaves the sound as it is")
	check(Settings.db(50) < 0.0, "half is quieter")


func test_odds_read_in_words() -> void:
	var t := TrailFx.odds({"success": 55, "mixed": 25, "failure": 20})
	check(t.contains("55% good") and t.contains("25% mixed") and t.contains("20% bad"), t)
	check(not TrailFx.odds({"success": 90, "mixed": 0, "failure": 10}).contains("mixed"), "parts at 0% are left out")


func test_title_hides_test_scenes_from_players() -> void:
	var src := FileAccess.get_file_as_string("res://src/ui/title_screen.gd")
	check(not src.contains("early test build"), "no 'early test build' subtitle")
	check(src.contains("DEV_SCENES"), "test scenes are behind dev mode")
