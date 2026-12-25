extends CharacterBody2D

signal died

@export var speed: float = 120.0
@export var health: int = 2
@export var damage: int = 1
@export var side_only: bool = false

func _ready() -> void:
	add_to_group("enemy")

func _physics_process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	velocity = global_position.direction_to(player.global_position) * speed
	move_and_slide()

	for i in get_slide_collision_count():
		var other := get_slide_collision(i).get_collider() as Node
		if other != null and other.is_in_group("player"):
			other.take_damage(damage)

func take_damage(amount: int) -> void:
	if health <= 0:
		return
	health -= amount
	if health <= 0:
		died.emit()
		queue_free()
