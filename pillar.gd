@tool
extends StaticBody2D

const RADIUS := 60.0

func _ready() -> void:
	add_to_group("wall")

func _draw() -> void:
	draw_circle(Vector2(6, 10), RADIUS, Color(0, 0, 0, 0.3))
	draw_circle(Vector2.ZERO, RADIUS, Color("59616b"))
	draw_circle(Vector2(-3, -5), RADIUS - 10.0, Color("7d8792"))
	draw_circle(Vector2(-6, -9), RADIUS - 26.0, Color("939da8"))
