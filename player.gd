extends CharacterBody2D

@export var speed: float = 300.0
@export var acceleration: float = 2000.0
@export var fire_rate: float = 0.2
@export var bullet_scene: PackedScene

var fire_cooldown: float = 0.0

func _physics_process(delta: float) -> void:
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = velocity.move_toward(direction*speed, acceleration*delta)
	move_and_slide()
	
	look_at(get_global_mouse_position())
	
	fire_cooldown -= delta
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and fire_cooldown <= 0.0:
		shoot()
		fire_cooldown = fire_rate
	
func shoot() -> void:
	var bullet := bullet_scene.instantiate() as Area2D
	get_parent().add_child(bullet)
	bullet.global_position = $Muzzle.global_position
	bullet.global_rotation = global_rotation
		
	
