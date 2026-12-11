extends Node2D
## 顶部跟随手指的“待掉落”星球（半透明）。

var level := 1:
	set(v):
		level = v
		queue_redraw()

func _draw() -> void:
	var c := PlanetData.color(level)
	c.a = 0.6
	draw_circle(Vector2.ZERO, PlanetData.radius(level), c)
