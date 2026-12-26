extends CharacterBody2D

signal died(enemy: Node2D)
signal health_changed(new_health: int)

@export var speed: float = 120.0
@export var health: int = 2
@export var damage: int = 1
@export var side_only: bool = false
@export var points: int = 1
@export var knockback_scale: float = 1.0

@export_group("Ranged")
@export var preferred_distance: float = 0.0
@export var shoot_interval: float = 0.0
@export var bullets_per_shot: int = 1
@export var enemy_bullet_scene: PackedScene

var knockback: Vector2 = Vector2.ZERO
var shoot_timer: float = 0.0
var shape_x: float = 0.0

func _ready() -> void:
	add_to_group("enemy")
	shoot_timer = shoot_interval
	shape_x = $CollisionShape2D.position.x

func _physics_process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var to_player := player.global_position - global_position
	var direction := to_player.normalized()
	face(to_player.x)

	var in_arena := Game.ARENA.has_point(global_position)
	var close_enough := in_arena and to_player.length() < preferred_distance
	velocity = knockback
	if not close_enough:
		velocity += direction * speed
	knockback = knockback.move_toward(Vector2.ZERO, 1500.0 * delta)
	move_and_slide()

	for i in get_slide_collision_count():
		var other := get_slide_collision(i).get_collider() as Node
		if other != null and other.is_in_group("player"):
			other.take_damage(damage)

	if shoot_interval > 0.0 and in_arena:
		shoot_timer -= delta
		if shoot_timer <= 0.0:
			shoot_timer = shoot_interval
			shoot(direction)

func face(x: float) -> void:
	# The knight faces the camera, so only the pumpkins turn.
	if side_only or absf(x) < 10.0:
		return
	$Sprite2D.flip_h = x < 0.0
	$CollisionShape2D.position.x = -shape_x if x < 0.0 else shape_x

func shoot(direction: Vector2) -> void:
	for i in bullets_per_shot:
		var bullet = enemy_bullet_scene.instantiate()
		bullet.position = position
		bullet.rotation = direction.angle() + TAU * i / bullets_per_shot
		get_parent().add_child(bullet)

func take_damage(amount: int, push: Vector2 = Vector2.ZERO) -> void:
	if health <= 0:
		return
	health -= amount
	health_changed.emit(maxi(health, 0))
	knockback = push * knockback_scale
	if health <= 0:
		Game.burst(global_position, Color.DARK_ORANGE, 20)
		Game.play("kill")
		Game.add_shake(4.0)
		died.emit(self)
		queue_free()
		return
	Game.play("hit")
	$Sprite2D.modulate = Color(4.0, 4.0, 4.0)
	create_tween().tween_property($Sprite2D, "modulate", Color.WHITE, 0.15)