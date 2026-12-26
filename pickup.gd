extends Area2D

const COLORS := {
	"heal": Color("5fd068"),
	"rapid": Color("ffb13d"),
	"shield": Color("5cb8ff"),
}

@export_enum("heal", "rapid", "shield") var kind: String = "heal"
@export var lifetime: float = 10.0

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _process(delta: float) -> void:
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
	# Blink during the last 3 seconds as a warning.
	visible = lifetime > 3.0 or fmod(lifetime, 0.3) > 0.12
	scale = Vector2.ONE * (1.0 + 0.08 * sin(lifetime * 6.0))

func _draw() -> void:
	draw_circle(Vector2.ZERO, 32.0, Color(0, 0, 0, 0.5))
	draw_circle(Vector2.ZERO, 27.0, COLORS[kind])
	match kind:
		"heal": # Cross
			draw_rect(Rect2(-5, -16, 10, 32), Color.WHITE)
			draw_rect(Rect2(-16, -5, 32, 10), Color.WHITE)
		"rapid": # Lightning bolt
			draw_colored_polygon(PackedVector2Array([
				Vector2(5, -18), Vector2(-11, 3), Vector2(-1, 3),
				Vector2(-5, 18), Vector2(11, -4), Vector2(1, -4)]), Color.WHITE)
		"shield":
			draw_colored_polygon(PackedVector2Array([
				Vector2(0, -17), Vector2(14, -10), Vector2(11, 7),
				Vector2(0, 17), Vector2(-11, 7), Vector2(-14, -10)]), Color.WHITE)

func _on_body_entered(body: Node2D) -> void:
	if is_queued_for_deletion() or not body.is_in_group("player"):
		return
	body.collect(kind)
	Game.burst(global_position, COLORS[kind], 14)
	Game.play("pickup")
	queue_free()
