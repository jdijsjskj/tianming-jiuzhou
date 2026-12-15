extends SceneTree
## 框架模拟测试：跑满一局逻辑（加速步进），验证经济/出兵/升朝/交战/AI/胜负不报错。

func _init() -> void:
	var scene: PackedScene = load("res://main.tscn")
	var game = scene.instantiate()
	get_root().add_child(game)
	# _ready 在 add_child 后触发，手动补一次确保地图已建
	if game.units.is_empty():
		game._ready()
	var steps := 0
	while steps < 8000 and game.game_over == "":
		game._process(0.1)
		steps += 1
		var t: float = game.game_time
		if steps % 50 == 0:
			game.train("blade")
			game.train("archer")
			game.train("worker")
		if steps == 300:
			game.build("house")
			game.build("tower")
		if steps % 100 == 0 and steps >= 700:
			game.age_up()
			if game.reform_pending.size() > 0:
				game.pick_reform(game.reform_pending[0]["id"])
			game.build("stable")
			game.build("workshop")
		if steps % 200 == 0:
			game.train("cavalry")
			game.train("ram")
			if game.game_time > 300.0:
				game.charge()
			game.cast_drum()
			game.cast_lightning()
		if steps % 1000 == 0:
			print("t=", int(t), " units=", game.units.size(), " res=", game.res,
				" age=", game.age, " tianming=", int(game.tianming), " war=", int(game.warspirit))
	print("SIM END t=", int(game.game_time), " over=", game.game_over,
		" units=", game.units.size(), " age=", game.age, " mods=", game.mods.keys())
	quit(0 if game.game_time > 120.0 else 1)
