extends CanvasLayer

signal upgrade_chosen(id: String)

const UPGRADES := {
	"fire_rate": "Quick trigger: shoot 20% faster",
	"damage": "Heavy rounds: +1 damage",
	"pierce": "Piercing: bullets pass through +1 enemy",
	"spread": "Spread: +1 bullet per shot",
	"launch": "Powder keg: faster, stronger launch",
	"health": "Repairs: +1 max health, heal 3",
}

# Static, so it survives a restart and the start menu shows only once.
static var started: bool = false

var mode: String = ""
var choices: Array = []
var option_count: int = 0
var score_label: Label
var wave_label: Label
var health_bar: ProgressBar
var boss_bar: ProgressBar
var combo_label: Label
var combo_bar: ProgressBar
var power_label: Label
var overlay: ColorRect
var box: VBoxContainer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	build()
	if not started:
		open_menu("start", "ARENA SURVIVAL",
			"Move: WASD / arrows     Shoot: left click\nLaunch: hold right click or Space, then release\nKnights block vertical shots. A launch shot breaks through.\nChain quick kills for a combo, and grab what enemies drop.",
			["Play"])

func build() -> void:
	health_bar = make_bar(Vector2(20, 18), Vector2(260, 28), Color("e5534b"))

	wave_label = make_label(24)
	wave_label.position = Vector2(440, 14)
	wave_label.size = Vector2(400, 36)
	add_child(wave_label)

	score_label = make_label(24)
	score_label.position = Vector2(860, 14)
	score_label.size = Vector2(400, 36)
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(score_label)

	boss_bar = make_bar(Vector2(340, 670), Vector2(600, 30), Color("a45ee5"))
	var boss_label := make_label(18)
	boss_label.text = "BOSS"
	boss_bar.add_child(boss_label)
	boss_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	boss_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	boss_bar.hide()

	combo_label = make_label(28)
	combo_label.position = Vector2(440, 52)
	combo_label.size = Vector2(400, 40)
	combo_label.add_theme_color_override("font_color", Color.GOLD)
	add_child(combo_label)
	combo_bar = make_bar(Vector2(560, 94), Vector2(160, 8), Color.GOLD)
	combo_bar.hide()

	power_label = make_label(20)
	power_label.position = Vector2(20, 52)
	power_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	add_child(power_label)

	overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.75)
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	center.add_child(box)
	overlay.hide()

func make_box(color: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	return style

func make_bar(at: Vector2, bar_size: Vector2, color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background", make_box(Color(0, 0, 0, 0.55), 4))
	bar.add_theme_stylebox_override("fill", make_box(color, 4))
	bar.position = at
	bar.size = bar_size
	bar.step = 0.01
	add_child(bar)
	return bar

func make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(520, 56)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 22)
	button.add_theme_stylebox_override("normal", make_box(Color("3b4a63"), 8))
	button.add_theme_stylebox_override("hover", make_box(Color("5674a8"), 8))
	button.add_theme_stylebox_override("pressed", make_box(Color("2b3548"), 8))
	return button

func add_volume_slider(bus: String, text: String) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	var label := make_label(20)
	label.text = text
	label.custom_minimum_size.x = 90.0
	row.add_child(label)
	var slider := HSlider.new()
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = Game.volumes[bus]
	slider.custom_minimum_size = Vector2(300, 28)
	slider.focus_mode = Control.FOCUS_NONE
	slider.value_changed.connect(func(value: float): Game.set_volume(bus, value))
	slider.drag_ended.connect(func(_changed: bool):
		Game.save_settings()
		Game.play("pickup"))
	row.add_child(slider)
	box.add_child(row)

func make_label(font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label

func open_menu(new_mode: String, title: String, message: String, options: Array) -> void:
	mode = new_mode
	option_count = options.size()
	for child in box.get_children():
		child.queue_free()
	var title_label := make_label(52)
	title_label.text = title
	title_label.add_theme_color_override("font_color", Color("ffb13d"))
	box.add_child(title_label)
	var message_label := make_label(22)
	message_label.text = message
	box.add_child(message_label)
	for i in options.size():
		var button := make_button("%d. %s" % [i + 1, options[i]])
		button.pressed.connect(choose.bind(i))
		box.add_child(button)
	if new_mode in ["start", "pause"]:
		add_volume_slider("Music", "Music")
		add_volume_slider("Sfx", "Sounds")
	overlay.show()
	get_tree().paused = true

func close_menu() -> void:
	mode = ""
	overlay.hide()
	get_tree().paused = false

func choose(index: int) -> void:
	match mode:
		"start":
			started = true
			close_menu()
		"pause":
			if index == 0:
				close_menu()
			else:
				restart()
		"upgrade":
			var id: String = choices[index]
			close_menu()
			upgrade_chosen.emit(id)
		"over":
			restart()

func restart() -> void:
	close_menu()
	get_tree().reload_current_scene()

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: int = event.physical_keycode
	if key == KEY_ESCAPE:
		if mode == "":
			open_menu("pause", "PAUSED", "Take a breath.", ["Resume", "Restart"])
		elif mode == "pause":
			close_menu()
	elif key == KEY_R and mode in ["pause", "over"]:
		restart()
	elif mode != "" and key >= KEY_1 and key < KEY_1 + option_count:
		choose(key - KEY_1)

func show_upgrades(wave: int) -> void:
	choices = UPGRADES.keys()
	choices.shuffle()
	choices = choices.slice(0, 3)
	var options: Array = []
	for id in choices:
		options.append(UPGRADES[id])
	open_menu("upgrade", "WAVE %d" % wave, "Choose an upgrade", options)

func show_game_over(score: int, high_score: int, is_record: bool) -> void:
	var message := "Score: %d     Best: %d" % [score, high_score]
	if is_record:
		message += "\nNew record!"
	open_menu("over", "GAME OVER", message, ["Play again"])

func update_health(health: int, max_health: int) -> void:
	health_bar.max_value = max_health
	health_bar.value = health

func update_stats(score: int, high_score: int, wave: int, kills: int, needed: int) -> void:
	score_label.text = "Score: %d     Best: %d" % [score, high_score]
	wave_label.text = "Wave %d     (%d/%d)" % [wave, kills, needed]

func show_boss(max_health: int) -> void:
	boss_bar.max_value = max_health
	boss_bar.value = max_health
	boss_bar.show()

func update_boss(health: int) -> void:
	boss_bar.value = health

func hide_boss() -> void:
	boss_bar.hide()

func update_combo(multiplier: int, time_left: float) -> void:
	combo_label.visible = multiplier > 1
	combo_bar.visible = multiplier > 1
	combo_label.text = "x%d COMBO" % multiplier
	combo_bar.max_value = 1.0
	combo_bar.value = time_left

func update_powers(rapid: float, shield: float) -> void:
	var lines: Array[String] = []
	if rapid > 0.0:
		lines.append("Rapid fire  %d" % ceili(rapid))
	if shield > 0.0:
		lines.append("Shield  %d" % ceili(shield))
	power_label.text = "\n".join(lines)
