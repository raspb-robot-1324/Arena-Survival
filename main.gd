extends Node2D
@export var enemy_scene: PackedScene
@export var armored_scene: PackedScene
@export var armored_from_wave: int = 3
@export var armored_chance: float = 0.3
@export var kills_per_wave: int = 10

var score: int = 0
var wave: int = 1
var game_over: bool = false

func _ready() -> void:
	$Player.global_position = get_viewport_rect().size / 2.0
	$Player.health_changed.connect(_on_player_health_changed)
	$Player.died.connect(_on_player_died)
	$SpawnTimer.timeout.connect(spawn_enemy)
	$SpawnTimer.start(1.5)
	$UI/GameOverLabel.hide()
	$UI/HealthLabel.text = "Health: %d" % $Player.health
	update_labels()
				
func _process(_delta: float) -> void:
	if game_over and Input.is_key_pressed(KEY_R):
		get_tree().reload_current_scene()
					
func spawn_enemy() -> void:
	var scene:= enemy_scene
	if wave >= armored_from_wave and randf() < armored_chance:
		scene = armored_scene
	var enemy = scene.instantiate()
	enemy.position = random_edge_position()
	enemy.speed += (wave - 1) * 10.0
	enemy.died.connect(_on_enemy_died)
	add_child(enemy)
				
func random_edge_position() -> Vector2:
	var screen := get_viewport_rect().size
	var margin := 50.0
	match randi_range(0,3):
		0: 
			return Vector2(randf_range(0.0, screen.x), -margin)
		1:
			return Vector2(randf_range(0.0, screen.x), screen.y+margin)
		2: 
			return Vector2(-margin, randf_range(0.0, screen.y))
		_: 
			return Vector2(screen.x+margin, randf_range(0.0, screen.y))
		
func update_labels() -> void:
	$UI/ScoreLabel.text = "Score: %d" % score
	$UI/WaveLabel.text = "Wave: %d" % wave
	
func _on_enemy_died() -> void:
	score += 1
	if score % kills_per_wave == 0:
		wave += 1
		$SpawnTimer.wait_time = maxf(0.3, $SpawnTimer.wait_time*0.85)
	update_labels()

func _on_player_health_changed(new_health: int) -> void:
	$UI/HealthLabel.text = "Health: %d" % new_health
	
func _on_player_died() -> void:
	game_over = true
	$SpawnTimer.stop()
	$UI/GameOverLabel.show()
		
