class_name PlanetData
## 10 级星球数据表。改数值只改这里。

const NAMES  = ["星尘", "陨石", "小行星", "月球", "火星", "地球", "木星", "恒星", "星系", "黑洞"]
const SCALE  = [1.0, 1.3, 1.6, 2.0, 2.4, 2.9, 3.5, 4.2, 5.0, 6.0]
const SCORES = [1, 3, 6, 10, 15, 21, 28, 36, 45, 55]
const COLORS = [
	Color("dcdcdc"), Color("8b7d6b"), Color("5c4a3a"), Color("c0c0c8"), Color("d2552d"),
	Color("2f7fd0"), Color("d9c08c"), Color("ffcc33"), Color("7b5cd6"), Color("111111"),
]
const BASE_RADIUS := 28.0      # 黑洞半径 168，直径 336，720 宽的容器放得下
const BLACKHOLE_BONUS := 500   # 两个黑洞对撞的奖励分
const MAX_LEVEL := 10

static func radius(lv: int) -> float:
	return BASE_RADIUS * SCALE[lv - 1]

static func color(lv: int) -> Color:
	return COLORS[lv - 1]
