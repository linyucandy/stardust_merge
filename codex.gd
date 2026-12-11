extends Control
## 星球图鉴：2 列 × 5 行。没发现的显示灰色和“？？？”。

const COLS := 2
const ROWS := 5

func _draw() -> void:
	var font := get_theme_default_font()
	var cw := size.x / COLS
	var ch := size.y / ROWS
	for i in PlanetData.MAX_LEVEL:
		var lv := i + 1
		var x0 := (i % COLS) * cw
		var y0 := floorf(i / float(COLS)) * ch
		var center := Vector2(x0 + 60.0, y0 + ch / 2.0)
		var r := 12.0 + lv * 3.0
		var known := Save.has_discovered(lv)
		draw_circle(center, r, PlanetData.color(lv) if known else Color(0.3, 0.3, 0.36))
		if known and lv == PlanetData.MAX_LEVEL:
			draw_arc(center, r * 1.15, 0.0, TAU, 40, Color("ffaa44"), 3.0)
		var label := "%d  %s" % [lv, PlanetData.NAMES[i] if known else "？？？"]
		draw_string(font, Vector2(x0 + 115.0, y0 + ch / 2.0 + 10.0), label,
			HORIZONTAL_ALIGNMENT_LEFT, cw - 120.0, 28, Color.WHITE if known else Color(0.6, 0.6, 0.65))
