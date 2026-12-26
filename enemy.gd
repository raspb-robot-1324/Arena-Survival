extends CharacterBody2D

signal died(enemy: Node2D)
signal health_changed(new_health: int)

enum State { CHASE, WINDUP, DASH, REST }

const DASH_RANGE := 650.0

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

@export_group("Special")
@export var dash_speed: float = 0.0 # Above 0: winds up, then dashes at you.
@export var split_scene: PackedScene # Set: breaks into these when it dies.
@export var split_count: int = 0
@export var has_rage: bool = false # Second phase below half health.

var max_health: int = 0
var knockback: Vector2 = Vector2.ZERO
var shoot_timer: float = 0.0
var shape_x: float = 0.0
var enraged: bool = false
var volley: int = 0

var state: State = State.CHASE
var state_timer: float = 1.0
var dash_direction: Vector2 = Vector2.ZERO

var avoid_direction: Vector2 = Vector2.ZERO
var avoid_timer: float = 0.0

func _ready() -> void:
	add_to_group("enemy")
	max_health = health
	shoot_timer = shoot_interval
	shape_x = $CollisionShape2D.position.x

func _physics_process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var to_player := player.global_position - global_position
	var in_arena := Game.ARENA.has_point(global_position)
	face(to_player.x)

	avoid_timer -= delta
	if dash_speed > 0.0:
		velocity = charger_velocity(delta, to_player, in_arena and can_see(player))
	elif in_arena and to_player.length() < preferred_distance and can_see(player):
		velocity = Vector2.ZERO
	else:
		velocity = steer(to_player) * speed
	velocity += knockback
	knockback = knockback.move_toward(Vector2.ZERO, 1500.0 * delta)
	move_and_slide()
	check_collisions(to_player)

	if shoot_interval > 0.0 and in_arena:
		shoot_timer -= delta
		if shoot_timer <= 0.0:
			shoot_timer = shoot_interval
			attack(to_player.angle())

func check_collisions(to_player: Vector2) -> void:
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		var other := collision.get_collider() as Node
		if other == null:
			continue
		if other.is_in_group("player"):
			other.take_damage(damage)
		elif other.is_in_group("wall"):
			walk_around(collision.get_normal(), to_player)
			if state == State.DASH:
				set_state(State.REST, 1.2) # Ran into a pillar: stunned.
				Game.add_shake(5.0)

func walk_around(normal: Vector2, to_player: Vector2) -> void:
	# Pick a side once, then keep it, so enemies don't jitter on a pillar.
	if avoid_timer <= 0.0:
		avoid_direction = normal.orthogonal()
		if avoid_direction.dot(to_player) < 0.0:
			avoid_direction = -avoid_direction
	elif normal.orthogonal().dot(avoid_direction) > 0.0:
		avoid_direction = normal.orthogonal()
	else:
		avoid_direction = -normal.orthogonal()
	avoid_timer = 0.35

func steer(to_player: Vector2) -> Vector2:
	if avoid_timer > 0.0:
		return (to_player.normalized() * 0.3 + avoid_direction).normalized()
	return to_player.normalized()

# False when a pillar (collision layer 2) is in the way.
func can_see(player: Node2D) -> bool:
	var space := get_world_2d().direct_space_state
	var side := global_position.direction_to(player.global_position).orthogonal() * 70.0
	# Three parallel rays, so the whole body fits, not just its center.
	for offset: Vector2 in [Vector2.ZERO, side, -side]:
		var from := global_position + offset
		var ray := PhysicsRayQueryParameters2D.create(from, player.global_position + offset, 2)
		if not space.intersect_ray(ray).is_empty():
			return false
	return true

func charger_velocity(delta: float, to_player: Vector2, can_dash: bool) -> Vector2:
	state_timer -= delta
	match state:
		State.WINDUP:
			if state_timer <= 0.0:
				set_state(State.DASH, 0.6)
				Game.play("dash")
			return Vector2.ZERO
		State.DASH:
			if state_timer <= 0.0:
				set_state(State.REST, 0.7)
			return dash_direction * dash_speed
		State.REST:
			if state_timer <= 0.0:
				set_state(State.CHASE, 1.0)
			return Vector2.ZERO
	if state_timer <= 0.0 and can_dash and to_player.length() < DASH_RANGE:
		dash_direction = to_player.normalized()
		set_state(State.WINDUP, 0.65)
	return steer(to_player) * speed

func set_state(new_state: State, time: float) -> void:
	state = new_state
	state_timer = time
	queue_redraw()

func _draw() -> void:
	# Show where a charger is about to dash.
	if state == State.WINDUP:
		var end := dash_direction * dash_speed * 0.6
		draw_line(Vector2.ZERO, end, Color(1.0, 0.2, 0.1, 0.35), 60.0)
		draw_line(Vector2.ZERO, end, Color(1.0, 0.5, 0.3, 0.8), 6.0)

func face(x: float) -> void:
	# The knight faces the camera, so only the pumpkins turn.
	if side_only or absf(x) < 10.0:
		return
	$Sprite2D.flip_h = x < 0.0
	$CollisionShape2D.position.x = -shape_x if x < 0.0 else shape_x

func attack(aim: float) -> void:
	volley += 1
	if enraged and volley % 2 == 0:
		# Aimed fan: 5 quick bullets.
		for i in 5:
			shoot(aim + (i - 2) * 0.2, 1.6)
		return
	# A ring, or a single shot. The enraged ring turns each time.
	var turn := volley * 0.13 if enraged else 0.0
	for i in bullets_per_shot:
		shoot(aim + turn + TAU * i / bullets_per_shot, 1.0)

func shoot(angle: float, speed_scale: float) -> void:
	var bullet = enemy_bullet_scene.instantiate()
	bullet.position = position
	bullet.rotation = angle
	bullet.speed *= speed_scale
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
	if has_rage and not enraged and health * 2 <= max_health:
		enrage()

func enrage() -> void:
	enraged = true
	speed *= 1.6
	shoot_interval *= 0.6
	shoot_timer = 0.8
	modulate = Color(1.0, 0.35, 0.35)
	Game.burst(global_position, Color.RED, 50)
	Game.popup(global_position - Vector2(0, 190), "ENRAGED!", Color.RED)
	Game.play("rage")
	Game.add_shake(18.0)
