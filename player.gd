extends CharacterBody2D

signal health_changed(new_health: int)
signal died

@export var speed: float = 300.0
@export var acceleration: float = 2000.0
@export var fire_rate: float = 0.35
@export var recoil: float = 150.0
@export var max_health: int = 5
@export var hurt_delay: float = 0.8
@export var bullet_scene: PackedScene

var health: int = 0
var fire_cooldown: float = 0.0
var hurt_cooldown: float = 0.0
var muzzle_y: float = 0.0
var was_pressed: bool = false

func _ready() -> void:
	add_to_group("player")
	health = max_health
	muzzle_y = $Muzzle.position.y

func _physics_process(delta: float) -> void:
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = velocity.move_toward(direction * speed, acceleration * delta)
	move_and_slide()
	global_position = global_position.clamp(Vector2.ZERO, get_viewport_rect().size)

	look_at(get_global_mouse_position())
	var aiming_left := get_global_mouse_position().x < global_position.x
	$Sprite2D.flip_v = aiming_left
	$Muzzle.position.y = -muzzle_y if aiming_left else muzzle_y

	hurt_cooldown -= delta
	fire_cooldown -= delta
	var pressed := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var just_clicked := pressed and not was_pressed
	if (just_clicked and fire_cooldown <= fire_rate - 0.2) or (pressed and fire_cooldown <= 0.0):
		shoot()
		fire_cooldown = fire_rate
	was_pressed = pressed

func shoot() -> void:
	var bullet := bullet_scene.instantiate() as Area2D
	get_parent().add_child(bullet)
	bullet.global_position = $Muzzle.global_position
	bullet.global_rotation = global_rotation
	velocity -= Vector2.RIGHT.rotated(global_rotation) * recoil

func take_damage(amount: int) -> void:
	if hurt_cooldown > 0.0 or health <= 0:
		return
	hurt_cooldown = hurt_delay
	health -= amount
	health_changed.emit(health)
	if health <= 0:
		died.emit()
		queue_free()
