extends Node
## 本地存档（自动加载名：Save）。
## 注意：user:// 在微信小游戏里能否持久保存取决于导出插件，真机必须测。
## 存不下时改这里，游戏代码不用动。

const PATH := "user://save.cfg"
var best := 0

func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		best = cfg.get_value("game", "best", 0)

func submit_score(s: int) -> void:
	if s > best:
		best = s
		var cfg := ConfigFile.new()
		cfg.set_value("game", "best", best)
		cfg.save(PATH)
