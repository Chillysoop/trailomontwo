class_name OptionsScreen
extends Control
## Options and the pause menu: music and sound volume, fullscreen, travel speed.
## On the road it opens with Esc (travel pauses) and adds "Save and quit to title".
##
##   var o := OptionsScreen.open(ui_layer, true); o.closed.connect(...); o.quit_to_title.connect(...)

signal closed
signal quit_to_title

const SCREEN := Vector2(640, 360)

var in_game := false
var _resume: Button


static func open(parent: Node, in_game_menu := false) -> OptionsScreen:
	var s := OptionsScreen.new()
	s.in_game = in_game_menu
	parent.add_child(s)
	return s


func _ready() -> void:
	Settings.load_once()
	size = SCREEN
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.04, 0.06, 0.7)
	dim.size = SCREEN
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var center := CenterContainer.new()
	center.size = SCREEN
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(250, 0)
	panel.add_theme_stylebox_override("panel", PreviewHud.box(Color(0.13, 0.10, 0.15, 0.97)))
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	panel.add_child(col)
	col.add_child(Rich.label("[b]%s[/b]" % ("Paused" if in_game else "Options"), 13))
	col.add_child(_slider("Music", Settings.music, func(v: int): Settings.music = v))
	col.add_child(_slider("Sound", Settings.sfx, func(v: int): Settings.sfx = v))
	var full := Ui.button("", 9)
	var show_full := func(): full.text = "Fullscreen (F11): %s" % ("On" if Settings.fullscreen else "Off")
	show_full.call()
	full.pressed.connect(func():
		Settings.fullscreen = not Settings.fullscreen
		Settings.save()
		show_full.call())
	col.add_child(full)
	var speed_row := HBoxContainer.new()
	speed_row.add_theme_constant_override("separation", 4)
	var speed_label := PreviewHud.label("Travel speed", 9)
	speed_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	speed_row.add_child(speed_label)
	var group := ButtonGroup.new()
	for s in Settings.SPEEDS:
		var b := Ui.button("%dx" % s, 9)
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = Settings.travel_speed == s
		b.pressed.connect(func():
			Settings.travel_speed = s
			Settings.save())
		speed_row.add_child(b)
	col.add_child(speed_row)
	var tips := Ui.button("", 9)
	var show_tips := func(): tips.text = "First-time tips: %s" % ("On" if Settings.hints else "Off")
	show_tips.call()
	tips.pressed.connect(func():
		Settings.hints = not Settings.hints
		# Turning them back on shows them all again.
		if Settings.hints:
			Settings.hints_seen = {}
		Settings.save()
		show_tips.call())
	col.add_child(tips)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	_resume = Ui.button("Back to the road" if in_game else "Done", 10)
	_resume.pressed.connect(close_screen)
	row.add_child(_resume)
	if in_game:
		var gap := Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(gap)
		var quit := Ui.button("Save and quit to title", 10)
		quit.pressed.connect(func():
			Settings.save()
			quit_to_title.emit())
		row.add_child(quit)
	col.add_child(row)
	_resume.grab_focus.call_deferred()


func _slider(text: String, value: int, on_change: Callable) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var l := PreviewHud.label(text, 9)
	l.custom_minimum_size = Vector2(44, 0)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = 0
	s.max_value = 100
	s.step = 5
	s.value = value
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(120, 12)
	row.add_child(s)
	var n := PreviewHud.label("%d" % value, 9)
	n.custom_minimum_size = Vector2(22, 0)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(n)
	s.value_changed.connect(func(v: float):
		n.text = "%d" % int(v)
		on_change.call(int(v))
		Settings.apply())
	s.drag_ended.connect(func(_changed: bool): Settings.save())
	return row


func close_screen() -> void:
	if is_queued_for_deletion():
		return
	Settings.save()
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_screen()
