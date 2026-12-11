extends Node
## 本地存档（自动加载名：Save）：最高分、音效开关、图鉴。
## 注意：user:// 在微信小游戏里能否持久保存取决于导出插件，真机必须测。

const PATH := "user://save.cfg"
var best := 0
var sound_on := true
var discovered: Array = []   # 已发现的星球等级

func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		best = cfg.get_value("game", "best", 0)
		discovered = cfg.get_value("game", "discovered", [])
		sound_on = cfg.get_value("settings", "sound_on", true)

func submit_score(s: int) -> void:
	if s > best:
		best = s
		_write()

## 第一次见到这个等级返回 true
func discover(lv: int) -> bool:
	if lv in discovered:
		return false
	discovered.append(lv)
	_write()
	return true

func has_discovered(lv: int) -> bool:
	return lv in discovered

func set_sound(on: bool) -> void:
	sound_on = on
	_write()

func _write() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "best", best)
	cfg.set_value("game", "discovered", discovered)
	cfg.set_value("settings", "sound_on", sound_on)
	cfg.save(PATH)
