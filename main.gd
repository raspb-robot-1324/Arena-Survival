extends Node2D

const SAVE_PATH := "user://save.cfg"
const SPAWN_MARGIN := 160.0

@export var enemy_scene: PackedScene
@export var armored_scene: PackedScene
@export var fast_scene: PackedScene
@export var ranged_scene: PackedScene
@export var boss_scene: PackedScene
@export var charger_scene: PackedScene
@export var splitter_scene: PackedScene
@export var pickup_scene: PackedScene
@export var kills_per_wave: int = 10
@export var boss_every: int = 5
@export var max_enemies: int = 35
@export var drop_chance: float = 0.1
@export var combo_time: float = 2.5

var score: int = 0
var high_score: int = 0
var wave: int = 1
var kills: int = 0
var game_over: bool = false
var combo: int = 0
var combo_left: float = 0.0
var camera: Camera2D

@onready var player = $Player
@onready var hud = $UI

func _ready() -> void:
	load_high_score()
	camera = Camera2D.new()
	camera.position = Game.ARENA.get_center()
	camera.zoom = Vector2.ONE * (get_viewport_rect().size.x / Game.ARENA.size.x)
	add_child(camera)

	player.global_position = Game.ARENA.get_center()
	player.health_changed.connect(hud.update_health)
	player.died.connect(_on_player_died)
	hud.upgrade_chosen.connect(player.apply_upgrade)
	hud.update_health(player.health, player.max_health)
	update_hud()

	$SpawnTimer.timeout.connect(_on_spawn_timer)
	$SpawnTimer.start(1.5)

func _process(delta: float) -> void:
	Game.shake = move_toward(Game.shake, 0.0, 40.0 * delta)
	camera.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * Game.shake
	combo_left = maxf(combo_left - delta, 0.0)
	if combo_left <= 0.0:
		combo = 0
	hud.update_combo(multiplier(), combo_left / combo_time)
	if not game_over:
		hud.update_powers(player.rapid_time, player.shield_time)

# Every 5 quick kills in a row add +1, up to x5.
func multiplier() -> int:
	return mini(1 + floori(combo / 5.0), 5)

func _draw() -> void:
	draw_rect(Game.ARENA, Color("3a4a3f"))
	for x in range(0, int(Game.ARENA.size.x), 120):
		draw_line(Vector2(x, 0), Vector2(x, Game.ARENA.size.y), Color("43554a"), 3.0)
	for y in range(0, int(Game.ARENA.size.y), 120):
		draw_line(Vector2(0, y), Vector2(Game.ARENA.size.x, y), Color("43554a"), 3.0)

func _on_spawn_timer() -> void:
	if get_tree().get_nodes_in_group("enemy").size() < max_enemies:
		spawn(pick_enemy())

func pick_enemy() -> PackedScene:
	# Each enemy joins from a certain wave. A bigger number means more common.
	var weights := {enemy_scene: 10.0}
	if wave >= 2:
		weights[fast_scene] = 5.0
	if wave >= 3:
		weights[armored_scene] = 4.0
	if wave >= 4:
		weights[ranged_scene] = 3.0
	if wave >= 6:
		weights[splitter_scene] = 3.0
	if wave >= 7:
		weights[charger_scene] = 3.0
	var total := 0.0
	for scene in weights:
		total += weights[scene]
	var roll := randf() * total
	for scene in weights:
		roll -= weights[scene]
		if roll <= 0.0:
			return scene
	return enemy_scene

func spawn(scene: PackedScene) -> Node2D:
	return spawn_at(scene, random_edge_position())

func spawn_at(scene: PackedScene, at: Vector2) -> Node2D:
	var enemy = scene.instantiate()
	enemy.position = at
	enemy.speed += minf((wave - 1) * 8.0, 100.0)
	enemy.died.connect(_on_enemy_died)
	add_child(enemy)
	return enemy

func random_edge_position() -> Vector2:
	var size := Game.ARENA.size
	match randi_range(0, 3):
		0:
			return Vector2(randf_range(0.0, size.x), -SPAWN_MARGIN)
		1:
			return Vector2(randf_range(0.0, size.x), size.y + SPAWN_MARGIN)
		2:
			return Vector2(-SPAWN_MARGIN, randf_range(0.0, size.y))
		_:
			return Vector2(size.x + SPAWN_MARGIN, randf_range(0.0, size.y))

func _on_enemy_died(enemy: Node2D) -> void:
	if game_over:
		return
	combo += 1
	combo_left = combo_time
	var earned: int = enemy.points * multiplier()
	score += earned
	if multiplier() > 1:
		Game.popup(enemy.position, "+%d" % earned, Color.GOLD)
	# call_deferred: new bodies can't be added in the middle of a physics step.
	if enemy.split_scene != null:
		split.call_deferred(enemy.split_scene, enemy.split_count, enemy.position)
	if enemy.has_rage:
		drop_pickup.call_deferred("heal", enemy.position)
	elif randf() < drop_chance:
		drop_pickup.call_deferred(pick_pickup(), enemy.position)
	kills += 1
	if kills == kills_needed():
		next_wave.call_deferred()
	update_hud()

func split(scene: PackedScene, count: int, at: Vector2) -> void:
	for i in count:
		spawn_at(scene, clear_position(at + Vector2.RIGHT.rotated(TAU * i / count) * 70.0))

func pick_pickup() -> String:
	# Hurt players find health more often.
	if randf() < (0.6 if player.health <= 2 else 0.3):
		return "heal"
	return ["rapid", "shield"].pick_random()

func drop_pickup(kind: String, at: Vector2) -> void:
	var pickup = pickup_scene.instantiate()
	pickup.kind = kind
	pickup.position = clear_position(at)
	add_child(pickup)

# Keeps a spot inside the arena and out of the pillars.
func clear_position(at: Vector2) -> Vector2:
	at = at.clamp(Game.ARENA.position + Vector2(80, 80), Game.ARENA.end - Vector2(80, 80))
	for pillar in get_tree().get_nodes_in_group("wall"):
		var away: Vector2 = at - pillar.global_position
		if away.length() < 120.0:
			var direction := away.normalized() if away.length() > 1.0 else Vector2.RIGHT
			at = pillar.global_position + direction * 120.0
	return at

# Every wave needs 2 more kills than the one before.
func kills_needed() -> int:
	return kills_per_wave + (wave - 1) * 2

func next_wave() -> void:
	if game_over:
		return
	wave += 1
	kills = 0
	$SpawnTimer.wait_time = maxf(0.45, 1.5 * pow(0.9, wave - 1))
	if wave % boss_every == 0 and not hud.boss_bar.visible:
		var boss = spawn(boss_scene)
		# Every boss is tougher than the last one.
		boss.health += 25 * (floori(wave / float(boss_every)) - 1)
		boss.max_health = boss.health
		hud.show_boss(boss.health)
		boss.health_changed.connect(hud.update_boss)
		boss.died.connect(func(_enemy): hud.hide_boss())
	update_hud()
	Game.play("wave")
	hud.show_upgrades(wave)

func update_hud() -> void:
	hud.update_stats(score, high_score, wave, kills, kills_needed())

func _on_player_died() -> void:
	game_over = true
	$SpawnTimer.stop()
	var is_record := score > high_score
	if is_record:
		high_score = score
		save_high_score()
	update_hud()
	await get_tree().create_timer(0.8).timeout
	hud.show_game_over(score, high_score, is_record)

func load_high_score() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) == OK:
		high_score = config.get_value("game", "high_score", 0)

func save_high_score() -> void:
	var config := ConfigFile.new()
	config.set_value("game", "high_score", high_score)
	config.save(SAVE_PATH)
