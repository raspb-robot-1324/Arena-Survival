extends Area2D

@export var speed: float = 800.0
@export var lifetime: float = 2.0
@export var damage: int = 1

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _physics_process(delta: float) -> void:
	position += transform.x * speed * delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()

func _on_body_entered(body: Node2D) -> void:
	if is_queued_for_deletion():
		return
	if body.is_in_group("enemy"):
		var direction := Vector2.RIGHT.rotated(global_rotation)
		var from_side := absf(direction.x) > absf(direction.y)
		if from_side or not body.side_only:
			body.take_damage(damage)
		queue_free()
