class_name MergeFx
extends Node2D
## 合成特效：一圈扩散光环 + 一团粒子，播完自动删除。

const RING_TIME := 0.35
const LIFE := 0.7

var radius := 40.0
var color := Color.WHITE
var amount := 12
var _t := 0.0

func _ready() -> void:
	var p := CPUParticles2D.new()   # 用 CPU 粒子，Web/小游戏兼容性好
	p.one_shot = true
	p.amount = amount
	p.lifetime = 0.5
	p.explosiveness = 1.0
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = radius * 2.0
	p.initial_velocity_max = radius * 4.0
	p.damping_min = radius * 3.0
	p.damping_max = radius * 5.0
	p.scale_amount_min = 4.0
	p.scale_amount_max = 8.0
	p.color = color
	add_child(p)
	p.emitting = true

func _process(delta: float) -> void:
	_t += delta
	if _t > LIFE:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var k := clampf(_t / RING_TIME, 0.0, 1.0)
	if k >= 1.0:
		return
	var c := color
	c.a = 1.0 - k
	draw_arc(Vector2.ZERO, radius * (0.6 + 0.9 * k), 0.0, TAU, 40, c, 1.0 + 6.0 * (1.0 - k))
