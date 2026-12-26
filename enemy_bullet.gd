extends Area2D

@export var speed: float = 330.0
@export var lifetime: float = 6.0
@export var damage: int = 1

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	
func _physics_process(delta: float) -> void:
	position += Vector2.RIGHT.rotated(rotation) * speed * delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
		
func _draw() -> void:
	draw_circle(Vector2.ZERO, 16.0,  Color.CRIMSON)
	draw_circle(Vector2.ZERO, 9.0, Color.LIGHT_YELLOW)
	
func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("wall"):
		queue_free()
	if body.is_in_group("player"):
		body.take_damage(damage)
		queue_free()
