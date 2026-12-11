extends Node
## 广告接口空壳（自动加载名：Ads）。
## 开通流量主后在这里接微信激励视频，游戏代码不用改。

signal rewarded(success: bool)

func is_available() -> bool:
	return false

func show_rewarded() -> void:
	rewarded.emit(false)   # 以后：看完广告再 emit(true)
