extends Node2D

const SAVE_PATH := "user://save.cfg"
const SPAWN_MARGIN := 160.0

@export var enemy_scene: PackedScene
@export var armored_scene: PackedScene
@export var fast_scene: PackedScene
@export var ranged_scene: PackedScene
@export var boss_scene: PackedScene
@export var kills_per_wave: int = 10
@export var boss_every: int = 5
@export var max_enemies: int = 35

var score: int = 0
var high_score: int = 0
var wave: int = 1
var kills: int = 0
var game_over: bool = false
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
	var roll := randf()
	if wave >= 4 and roll < 0.15:
		return ranged_scene
	if wave >= 3 and roll < 0.35:
		return armored_scene
	if wave >= 2 and roll < 0.6:
		return fast_scene
	return enemy_scene

func spawn(scene: PackedScene) -> Node2D:
	var enemy = scene.instantiate()
	enemy.position = random_edge_position()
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
	score += enemy.points
	kills += 1
	if kills == kills_per_wave:
		# Wait until the physics step ends before spawning a boss.
		next_wave.call_deferred()
	update_hud()

func next_wave() -> void:
	if game_over:
		return
	wave += 1
	kills = 0
	$SpawnTimer.wait_time = maxf(0.45, 1.5 * pow(0.9, wave - 1))
	if wave % boss_every == 0 and not hud.boss_bar.visible:
		var boss = spawn(boss_scene)
		hud.show_boss(boss.health)
		boss.health_changed.connect(hud.update_boss)
		boss.died.connect(func(_enemy): hud.hide_boss())
	update_hud()
	Game.play("wave")
	hud.show_upgrades(wave)

func update_hud() -> void:
	hud.update_stats(score, high_score, wave, kills, kills_per_wave)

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
