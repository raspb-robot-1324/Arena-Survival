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
var overlay: ColorRect
var box: VBoxContainer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	build()
	if not started:
		open_menu("start", "ARENA SURVIVAL",
			"Move: WASD / arrows     Shoot: left click\nLaunch: hold right click or Space, then release\nKnights block vertical shots. A launch shot breaks through.",
			["Play"])

func build() -> void:
	health_bar = ProgressBar.new()
	health_bar.position = Vector2(20, 18)
	health_bar.size = Vector2(260, 28)
	health_bar.show_percentage = false
	health_bar.modulate = Color(1.0, 0.45, 0.4)
	add_child(health_bar)

	wave_label = make_label(24)
	wave_label.position = Vector2(440, 14)
	wave_label.size = Vector2(400, 36)
	add_child(wave_label)

	score_label = make_label(24)
	score_label.position = Vector2(860, 14)
	score_label.size = Vector2(400, 36)
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(score_label)

	boss_bar = ProgressBar.new()
	boss_bar.position = Vector2(340, 670)
	boss_bar.size = Vector2(600, 30)
	boss_bar.show_percentage = false
	boss_bar.modulate = Color(0.85, 0.5, 1.0)
	add_child(boss_bar)
	var boss_label := make_label(18)
	boss_label.text = "BOSS"
	boss_bar.add_child(boss_label)
	boss_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	boss_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	boss_bar.hide()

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
	box.add_child(title_label)
	var message_label := make_label(22)
	message_label.text = message
	box.add_child(message_label)
	for i in options.size():
		var button := Button.new()
		button.text = "%d. %s" % [i + 1, options[i]]
		button.custom_minimum_size = Vector2(520, 56)
		button.add_theme_font_size_override("font_size", 22)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(choose.bind(i))
		box.add_child(button)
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