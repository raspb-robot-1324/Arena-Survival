extends Area2D

@export var speed: float = 1000.0
@export var lifetime: float = 2.0
@export var damage: int = 1
@export var knockback: float = 250.0

var pierce: int = 0
var breaks_armor: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _physics_process(delta: float) -> void:
	position += Vector2.RIGHT.rotated(rotation) * speed * delta
	lifetime -= delta
	if lifetime <= 0.0 or not Game.ARENA.grow(40.0).has_point(global_position):
		queue_free()

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("wall") and not is_queued_for_deletion():
		Game.burst(global_position, Color.LIGHT_GRAY, 5)
		queue_free()
	if is_queued_for_deletion() or not body.is_in_group("enemy"):
		return
	var direction := Vector2.RIGHT.rotated(global_rotation)
	var from_side := absf(direction.x) > absf(direction.y)
	if body.side_only and not from_side and not breaks_armor:
		Game.burst(global_position, Color.LIGHT_GRAY, 8)
		Game.play("blocked")
		queue_free()
		return
	body.take_damage(damage, direction * knockback)
	Game.burst(global_position, Color.ORANGE, 6)
	if pierce <= 0:
		queue_free()
	pierce -= 1
