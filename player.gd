extends CharacterBody2D

signal health_changed(new_health: int, new_max: int)
signal died

@export var speed: float = 360.0
@export var acceleration: float = 2000.0
@export var launch_drag: float = 1500.0
@export var fire_rate: float = 0.3
@export var recoil: float = 350.0
@export var charge_time: float = 0.7
@export var launch_recoil: float = 1100.0
@export var max_health: int = 5
@export var hurt_delay: float = 0.8
@export var bullet_scene: PackedScene

var health: int = 0
var fire_cooldown: float = 0.0
var hurt_cooldown: float = 0.0
var shot_buffer: float = 0.0
var charge: float = 0.0
var muzzle_y: float = 0.0
var was_pressed: bool = false

# Changed by upgrades
var bullet_damage: int = 1
var pierce: int = 0
var extra_bullets: int = 0

# Seconds left on each power-up
var rapid_time: float = 0.0
var shield_time: float = 0.0

func _ready() -> void:
	add_to_group("player")
	health = max_health
	muzzle_y = $Muzzle.position.y

func _physics_process(delta: float) -> void:
	move(delta)
	aim()
	hurt_cooldown -= delta
	fire_cooldown -= delta
	shot_buffer -= delta
	rapid_time = maxf(rapid_time - delta, 0.0)
	shield_time = maxf(shield_time - delta, 0.0)
	queue_redraw()
	modulate.a = 0.5 if hurt_cooldown > 0.0 else 1.0
	handle_charge(delta)
	handle_shooting()

func move(delta: float) -> void:
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	# Slow down more gently after a big recoil, so launches carry you.
	var rate := launch_drag if velocity.length() > speed else acceleration
	velocity = velocity.move_toward(direction * speed, rate * delta)
	move_and_slide()
	var edge := Vector2(70.0, 70.0)
	global_position = global_position.clamp(Game.ARENA.position + edge, Game.ARENA.end - edge)

func aim() -> void:
	look_at(get_global_mouse_position())
	var aiming_left := get_global_mouse_position().x < global_position.x
	$Sprite2D.flip_v = aiming_left
	$Muzzle.position.y = -muzzle_y if aiming_left else muzzle_y

func handle_charge(delta: float) -> void:
	var charging := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or Input.is_key_pressed(KEY_SPACE)
	if charging:
		charge = minf(charge + delta / charge_time, 1.0)
		$Sprite2D.modulate = Color.WHITE.lerp(Color(2.5, 1.6, 0.6), charge)
	elif charge > 0.0:
		if charge >= 1.0:
			launch_shot()
		charge = 0.0
		$Sprite2D.modulate = Color.WHITE

func handle_shooting() -> void:
	var pressed := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if pressed and not was_pressed:
		shot_buffer = 0.15 # Remember a click made slightly too early.
	was_pressed = pressed
	if charge <= 0.0 and fire_cooldown <= 0.0 and (pressed or shot_buffer > 0.0):
		shoot()
		fire_cooldown = fire_rate * (0.5 if rapid_time > 0.0 else 1.0)
		shot_buffer = 0.0

func shoot() -> void:
	var count := 1 + extra_bullets
	for i in count:
		spawn_bullet((i - (count - 1) / 2.0) * 0.14)
	velocity -= Vector2.RIGHT.rotated(global_rotation) * recoil
	Game.play("shoot")
	Game.add_shake(2.0)

func launch_shot() -> void:
	var bullet = spawn_bullet(0.0)
	bullet.scale = Vector2(2.5, 2.5)
	bullet.damage = bullet_damage * 4
	bullet.pierce = pierce + 3
	bullet.breaks_armor = true
	velocity = -Vector2.RIGHT.rotated(global_rotation) * launch_recoil
	hurt_cooldown = maxf(hurt_cooldown, 0.25) # Short dodge window.
	fire_cooldown = fire_rate
	Game.play("launch")
	Game.add_shake(10.0)

func spawn_bullet(angle_offset: float) -> Node2D:
	var bullet = bullet_scene.instantiate()
	bullet.damage = bullet_damage
	bullet.pierce = pierce
	get_parent().add_child(bullet)
	bullet.global_position = $Muzzle.global_position
	bullet.global_rotation = global_rotation + angle_offset
	return bullet

func take_damage(amount: int) -> void:
	if shield_time > 0.0:
		return
	if hurt_cooldown > 0.0 or health <= 0:
		return
	hurt_cooldown = hurt_delay
	health = maxi(health - amount, 0)
	health_changed.emit(health, max_health)
	Game.play("hurt")
	Game.add_shake(14.0)
	if health <= 0:
		Game.burst(global_position, Color.ORANGE_RED, 40)
		died.emit()
		queue_free()

func heal(amount: int) -> void:
	health = mini(health + amount, max_health)
	health_changed.emit(health, max_health)

func collect(kind: String) -> void:
	match kind:
		"heal":
			heal(1)
			Game.popup(global_position, "+1 HEALTH", Color("5fd068"))
		"rapid":
			rapid_time = 6.0
			Game.popup(global_position, "RAPID FIRE", Color("ffb13d"))
		"shield":
			shield_time = 5.0
			Game.popup(global_position, "SHIELD", Color("5cb8ff"))

func _draw() -> void:
	# The shield blinks during its last second.
	if shield_time > 1.0 or fmod(shield_time, 0.2) > 0.1:
		draw_circle(Vector2.ZERO, 100.0, Color(0.36, 0.72, 1.0, 0.2))
		draw_arc(Vector2.ZERO, 100.0, 0.0, TAU, 48, Color(0.5, 0.8, 1.0, 0.9), 5.0)

func apply_upgrade(id: String) -> void:
	match id:
		"fire_rate":
			fire_rate = maxf(fire_rate * 0.8, 0.1)
		"damage":
			bullet_damage += 1
		"pierce":
			pierce += 1
		"spread":
			extra_bullets += 1
		"launch":
			charge_time = maxf(charge_time * 0.75, 0.2)
			launch_recoil += 150.0
		"health":
			max_health += 1
			heal(3)
