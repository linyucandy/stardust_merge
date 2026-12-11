extends Node
## 音效管理（自动加载名：Sfx）。声音文件在 res://sfx/，是程序合成的占位音效，以后可直接替换同名 wav。

const NAMES := ["drop", "merge", "blackhole", "gameover", "click", "goal", "unlock"]
const POOL_SIZE := 8

var enabled := true
var _streams := {}
var _players: Array[AudioStreamPlayer] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # 暂停时按钮音效也能响
	for n in NAMES:
		var s = load("res://sfx/%s.wav" % n)
		if s:
			_streams[n] = s
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	enabled = Save.sound_on

func play(sound: String, pitch := 1.0, volume_db := 0.0) -> void:
	if not enabled or not _streams.has(sound):
		return
	for p in _players:
		if not p.playing:
			p.stream = _streams[sound]
			p.pitch_scale = pitch
			p.volume_db = volume_db
			p.play()
			return
