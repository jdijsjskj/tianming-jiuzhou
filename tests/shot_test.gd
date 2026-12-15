extends SceneTree
## 截图测试：推进到交战阶段截一帧存 /tmp/rts-shot.png

var game
var frames := 0

func _init() -> void:
	var scene: PackedScene = load("res://main.tscn")
	game = scene.instantiate()
	get_root().add_child(game)
	if game.units.is_empty():
		game._ready()
	for i in 1400:
		game._process(0.1)
		if i % 60 == 0:
			game.train("blade")
			game.train("archer")
	game.charge()
	for i in 500:
		game._process(0.1)

func _process(_delta: float) -> bool:
	frames += 1
	if frames == 5:
		var img := get_root().get_texture().get_image()
		img.save_png("/tmp/rts-shot.png")
		print("SHOT SAVED t=", int(game.game_time), " units=", game.units.size())
		return true
	return false
