extends Node2D
## 《天命：九州速战》第一版可玩框架
## 帝国时代类快节奏 RTS：3资源 / 两次升朝+变法三选一 / 龙脉天命 / 战鼓 / 决战时刻
## 设计辅助：DeepSeek V4.1 Flash（见 docs/DeepSeek框架设计.md）

const WORLD := Vector2(1280, 720)
const VEIN_POS := Vector2(640, 360)
const VEIN_RADIUS := 95.0

const UNIT := {
	"worker": {"name": "民夫", "hp": 50.0, "atk": 3.0, "range": 22.0, "speed": 95.0, "cost": {"food": 35}, "time": 5.0, "pop": 1, "r": 13.0, "letter": "民"},
	"blade": {"name": "刀盾", "hp": 140.0, "atk": 12.0, "range": 26.0, "speed": 100.0, "cost": {"food": 35, "copper": 10}, "time": 6.0, "pop": 1, "r": 15.0, "letter": "刀"},
	"spear": {"name": "长枪", "hp": 110.0, "atk": 10.0, "range": 30.0, "speed": 90.0, "cost": {"food": 30, "wood": 15}, "time": 7.0, "pop": 1, "r": 15.0, "letter": "枪"},
	"archer": {"name": "弓手", "hp": 70.0, "atk": 9.0, "range": 150.0, "speed": 95.0, "cost": {"food": 30, "wood": 25}, "time": 8.0, "pop": 1, "r": 14.0, "letter": "弓"},
	"cavalry": {"name": "轻骑", "hp": 130.0, "atk": 13.0, "range": 26.0, "speed": 145.0, "cost": {"food": 50, "copper": 25}, "time": 9.0, "pop": 1, "r": 16.0, "letter": "骑"},
	"ram": {"name": "冲车", "hp": 260.0, "atk": 40.0, "range": 34.0, "speed": 66.0, "cost": {"wood": 80, "copper": 40}, "time": 12.0, "pop": 2, "r": 20.0, "letter": "冲"},
}
const BUILDING := {
	"townhall": {"name": "主城", "hp": 2600.0, "cost": {}, "size": Vector2(110, 90)},
	"house": {"name": "民居", "hp": 400.0, "cost": {"wood": 45}, "size": Vector2(56, 48)},
	"barracks": {"name": "兵营", "hp": 800.0, "cost": {"wood": 70}, "size": Vector2(76, 60)},
	"range": {"name": "靶场", "hp": 700.0, "cost": {"wood": 80}, "size": Vector2(76, 60)},
	"stable": {"name": "马厩", "hp": 700.0, "cost": {"wood": 90, "copper": 20}, "size": Vector2(76, 60)},
	"workshop": {"name": "工坊", "hp": 900.0, "cost": {"wood": 100, "copper": 50}, "size": Vector2(82, 64)},
	"tower": {"name": "箭塔", "hp": 600.0, "cost": {"wood": 60, "copper": 20}, "size": Vector2(46, 46)},
}
const COUNTER := {
	"blade>spear": 1.3, "spear>cavalry": 2.0, "cavalry>archer": 1.6, "archer>blade": 1.5,
	"spear>blade": 0.75, "cavalry>spear": 0.75, "archer>cavalry": 0.75, "blade>archer": 0.75,
}
const REFORMS := [
	{"id": "qin", "name": "秦制·军功爵", "desc": "刀盾/长枪造价-20%，击杀+2铜"},
	{"id": "tang", "name": "唐风·府兵", "desc": "轻骑训练-25%，移速+10%"},
	{"id": "song", "name": "宋工·神臂", "desc": "弓手射程+25，克刀盾更强"},
	{"id": "ming", "name": "明火·器局", "desc": "冲车造价-20%，拆建筑+20%"},
	{"id": "shang", "name": "商路·市舶", "desc": "铜采集+25%"},
	{"id": "tun", "name": "屯田·粮仓", "desc": "粮采集+20%，民夫训练-20%"},
]
const AGE_NAMES := ["部族", "王朝", "帝国"]
const AGE_COST := [{}, {"food": 90, "wood": 70, "copper": 50}, {"food": 220, "wood": 150, "copper": 120}]

var res := {"food": 180.0, "wood": 120.0, "copper": 60.0}
var ai_res := {"food": 180.0, "wood": 120.0, "copper": 60.0}
var pop_cap := 20
var age := 0
var ai_age := 0
var tianming := 0.0
var warspirit := 0.0
var drum_left := 0.0
var game_time := 0.0
var speed_mult := 1.0
var units: Array = []
var buildings: Array = []
var nodes_res: Array = []
var queue: Array = []
var effects: Array = []
var selected: Array = []
var next_id := 1
var mods := {}
var reform_pending: Array = []
var game_over := ""
var ai_train_t := 4.0
var ai_wave_t := 45.0
var ui_refresh_t := 0.0
var drag_start := Vector2.ZERO
var dragging := false

var hud: Label
var msg_label: Label
var buttons := {}
var reform_box: HBoxContainer

func _ready() -> void:
	randomize()
	_setup_map()
	_setup_ui()
	_show_msg("开局：点兵种按钮出兵，点我方兵选中，再点地面移动/点敌人进攻。抢中央龙脉攒天雷！")

func _setup_map() -> void:
	# 资源点：双方各粮木铜，中央铜
	for side in [0, 1]:
		var bx := 150.0 if side == 0 else 1130.0
		var dir := 1.0 if side == 0 else -1.0
		nodes_res.append({"type": "food", "pos": Vector2(bx + dir * 40, 150), "team": side})
		nodes_res.append({"type": "wood", "pos": Vector2(bx + dir * 30, 560), "team": side})
		nodes_res.append({"type": "copper", "pos": Vector2(bx + dir * 130, 610), "team": side})
	nodes_res.append({"type": "copper", "pos": VEIN_POS + Vector2(0, 150), "team": -1})
	# 建筑
	_add_building(0, "townhall", Vector2(150, 360))
	_add_building(0, "barracks", Vector2(270, 270))
	_add_building(0, "range", Vector2(270, 450))
	_add_building(0, "house", Vector2(120, 220))
	_add_building(1, "townhall", Vector2(1130, 360))
	_add_building(1, "barracks", Vector2(1010, 270))
	_add_building(1, "range", Vector2(1010, 450))
	_add_building(1, "tower", Vector2(960, 360))
	# 初始单位：6民夫+2刀盾
	for side in [0, 1]:
		var bx := 230.0 if side == 0 else 1050.0
		var kinds := ["food", "food", "food", "wood", "wood", "copper"]
		for i in 6:
			var u := _add_unit(side, "worker", Vector2(bx + randf_range(-30, 30), 300 + i * 24))
			u["gather"] = kinds[i]
		for i in 2:
			_add_unit(side, "blade", Vector2(bx + (40 if side == 0 else -40), 330 + i * 55))

func _add_building(team: int, type: String, pos: Vector2) -> Dictionary:
	var b := {"id": next_id, "team": team, "type": type, "pos": pos,
		"hp": BUILDING[type]["hp"], "maxhp": BUILDING[type]["hp"], "cd": 0.0}
	next_id += 1
	buildings.append(b)
	return b

func _add_unit(team: int, type: String, pos: Vector2) -> Dictionary:
	var d: Dictionary = UNIT[type]
	var hp: float = d["hp"]
	if team == 0 and age == 2 and type in ["blade", "spear", "archer"]:
		hp *= 1.15
	var u := {"id": next_id, "team": team, "type": type, "pos": pos, "hp": hp, "maxhp": hp,
		"dest": pos, "has_dest": false, "cd": 0.0, "gather": "", "march": false}
	next_id += 1
	units.append(u)
	return u

func _pop_used(team: int) -> int:
	var n := 0
	for u in units:
		if u["team"] == team:
			n += int(UNIT[u["type"]]["pop"])
	if team == 0:
		for q in queue:
			n += int(UNIT[q["type"]]["pop"])
	return n

func _can_afford(cost: Dictionary, pool: Dictionary) -> bool:
	for k in cost:
		if pool.get(k, 0.0) < float(cost[k]):
			return false
	return true

func _pay(cost: Dictionary, pool: Dictionary) -> void:
	for k in cost:
		pool[k] = pool.get(k, 0.0) - float(cost[k])

func _unit_cost(type: String) -> Dictionary:
	var c: Dictionary = UNIT[type]["cost"].duplicate()
	if type in ["blade", "spear"] and mods.has("qin"):
		for k in c: c[k] = int(c[k] * 0.8)
	if type == "ram" and mods.has("ming"):
		for k in c: c[k] = int(c[k] * 0.8)
	return c

func _train_time(type: String) -> float:
	var t: float = UNIT[type]["time"]
	if age >= 1: t *= 0.9
	if type == "cavalry" and mods.has("tang"): t *= 0.75
	if type == "worker" and mods.has("tun"): t *= 0.8
	return t

func _has_building(team: int, type: String) -> bool:
	for b in buildings:
		if b["team"] == team and b["type"] == type and b["hp"] > 0:
			return true
	return false

func _building_pos(team: int, type: String) -> Vector2:
	for b in buildings:
		if b["team"] == team and b["type"] == type and b["hp"] > 0:
			return b["pos"] + Vector2(0, 70)
	return Vector2(230, 430) if team == 0 else Vector2(1050, 430)

# ---------- 玩家操作 ----------
func train(type: String) -> void:
	if game_over != "":
		return
	var need: String = {"worker": "townhall", "blade": "barracks", "spear": "barracks",
		"archer": "range", "cavalry": "stable", "ram": "workshop"}[type]
	if not _has_building(0, need):
		_show_msg("需要先造" + BUILDING[need]["name"])
		return
	if type in ["cavalry", "ram"] and age < 1:
		_show_msg("升到王朝后解锁")
		return
	var cost := _unit_cost(type)
	if not _can_afford(cost, res):
		_show_msg("资源不够")
		return
	if _pop_used(0) + int(UNIT[type]["pop"]) > pop_cap:
		_show_msg("人口满了，造民居")
		return
	_pay(cost, res)
	queue.append({"type": type, "left": _train_time(type), "total": _train_time(type)})

func build(type: String) -> void:
	if game_over != "" or _has_building(0, type) and type != "house" and type != "tower":
		if type != "house" and type != "tower":
			_show_msg("已经有了")
		return
	if type in ["stable", "workshop"] and age < 1:
		_show_msg("升到王朝后解锁")
		return
	var cost: Dictionary = BUILDING[type]["cost"]
	if not _can_afford(cost, res):
		_show_msg("资源不够")
		return
	_pay(cost, res)
	var slots := [Vector2(270, 150), Vector2(270, 570), Vector2(390, 270), Vector2(390, 450),
		Vector2(120, 500), Vector2(390, 360), Vector2(500, 200), Vector2(500, 520)]
	var pos: Vector2 = slots[buildings.size() % slots.size()]
	_add_building(0, type, pos)
	if type == "house":
		pop_cap = mini(pop_cap + 8, 60)
	_show_msg(BUILDING[type]["name"] + "建成")

func age_up() -> void:
	if age >= 2 or reform_pending.size() > 0:
		return
	if age == 0 and game_time < 60.0:
		_show_msg("开局60秒后可升王朝（快节奏版）")
		return
	if age == 1 and tianming < 20.0:
		_show_msg("升帝国需要天命≥20，去抢中央龙脉")
		return
	if not _can_afford(AGE_COST[age + 1], res):
		_show_msg("升朝资源不够")
		return
	_pay(AGE_COST[age + 1], res)
	age += 1
	_show_msg("升入" + AGE_NAMES[age] + "！选一张变法卡")
	var pool := REFORMS.filter(func(r): return not mods.has(r["id"]))
	pool.shuffle()
	reform_pending = pool.slice(0, 3)
	_refresh_reform_ui()

func pick_reform(id: String) -> void:
	mods[id] = true
	reform_pending = []
	_refresh_reform_ui()
	for r in REFORMS:
		if r["id"] == id:
			_show_msg("变法：" + r["name"] + " — " + r["desc"])

func cast_drum() -> void:
	if warspirit < 100.0:
		_show_msg("战意未满，击杀/占龙脉攒战意")
		return
	warspirit = 0.0
	drum_left = 8.0
	_show_msg("战鼓擂响！全军移速+30% 攻速+25%（8秒）")

func cast_lightning() -> void:
	if tianming < 60.0:
		_show_msg("天命未满60，占中央龙脉攒天命")
		return
	# 自动劈敌方最密集处
	var best := Vector2(1130, 360)
	var best_n := -1
	for u in units:
		if u["team"] != 1:
			continue
		var n := 0
		for v in units:
			if v["team"] == 1 and v["pos"].distance_to(u["pos"]) < 110.0:
				n += 1
		if n > best_n:
			best_n = n
			best = u["pos"]
	tianming = 0.0
	var dmg := 60.0 * (1.3 if age == 2 else 1.0)
	effects.append({"kind": "bolt", "pos": best, "t": 0.6})
	for u in units:
		if u["team"] == 1 and u["pos"].distance_to(best) < 110.0:
			_damage_unit(u, dmg, null)
	for b in buildings:
		if b["team"] == 1 and b["pos"].distance_to(best) < 110.0:
			_damage_building(b, dmg * 0.5)
	_show_msg("天命天雷！劈中敌军")

func select_all_army() -> void:
	selected.clear()
	for u in units:
		if u["team"] == 0 and u["type"] != "worker":
			selected.append(u["id"])
	_show_msg("已全选战斗部队 " + str(selected.size()) + " 人，点地面移动")

func charge() -> void:
	if selected.is_empty():
		select_all_army()
	for u in units:
		if u["id"] in selected:
			u["march"] = true
			u["has_dest"] = false
	_show_msg("全军冲锋！自动寻敌")

# ---------- 战斗 ----------
func _damage_unit(u: Dictionary, dmg: float, attacker) -> void:
	if u["hp"] <= 0:
		return
	u["hp"] -= dmg
	if u["hp"] <= 0:
		effects.append({"kind": "die", "pos": u["pos"], "t": 0.5, "team": u["team"]})
		if u["team"] == 1:
			warspirit = minf(warspirit + 3.0, 100.0)
			if mods.has("qin"):
				res["copper"] += 2.0
		selected.erase(u["id"])

func _damage_building(b: Dictionary, dmg: float) -> void:
	if b["hp"] <= 0:
		return
	b["hp"] -= dmg
	if b["hp"] <= 0:
		effects.append({"kind": "boom", "pos": b["pos"], "t": 0.8, "team": b["team"]})
		if b["team"] == 1:
			warspirit = minf(warspirit + 10.0, 100.0)
		if b["type"] == "townhall":
			game_over = "胜利！敌方主城已摧毁" if b["team"] == 1 else "败北，主城陷落"
			_show_msg(game_over)

func _nearest_enemy(u: Dictionary, aggro: float):
	var best = null
	var best_d := aggro
	for v in units:
		if v["team"] != u["team"] and v["hp"] > 0:
			var d: float = u["pos"].distance_to(v["pos"])
			if d < best_d:
				best_d = d
				best = v
	return best

func _nearest_enemy_building(u: Dictionary):
	var best = null
	var best_d := 1e9
	for b in buildings:
		if b["team"] != u["team"] and b["hp"] > 0:
			var d: float = u["pos"].distance_to(b["pos"])
			if d < best_d:
				best_d = d
				best = b
	return best

func _attack_mult(att_type: String, def_type: String, def_is_building: bool) -> float:
	if att_type == "ram":
		return 2.5 * (1.2 if mods.has("ming") else 1.0) if def_is_building else 0.125
	if def_type == "ram":
		return 1.5
	var m: float = COUNTER.get(att_type + ">" + def_type, 1.0)
	if att_type == "archer" and def_type == "blade" and mods.has("song"):
		m = 1.8
	return m

# ---------- 主循环 ----------
func _process(delta: float) -> void:
	var dt := delta * speed_mult
	if game_over == "":
		game_time += dt
		_update_economy(dt)
		_update_queue(dt)
		_update_ai(dt)
		_update_units(dt)
		_update_towers(dt)
		_update_vein(dt)
		_check_timer_end()
	for e in effects:
		e["t"] -= delta
	effects = effects.filter(func(e): return e["t"] > 0.0)
	units = units.filter(func(u): return u["hp"] > 0)
	buildings = buildings.filter(func(b): return b["hp"] > 0 or b["type"] == "townhall")
	ui_refresh_t -= delta
	if ui_refresh_t <= 0.0:
		ui_refresh_t = 0.25
		_refresh_hud()
	queue_redraw()

func _update_economy(dt: float) -> void:
	var rate := {"food": 1.0, "wood": 0.8, "copper": 0.7}
	for u in units:
		if u["type"] != "worker" or u["gather"] == "":
			continue
		var pool: Dictionary = res if u["team"] == 0 else ai_res
		var r: float = rate[u["gather"]]
		if u["team"] == 0:
			if u["gather"] == "copper" and mods.has("shang"): r *= 1.25
			if u["gather"] == "food" and mods.has("tun"): r *= 1.2
		pool[u["gather"]] += r * dt
		# 民夫遇敌逃回主城
		var threat = _nearest_enemy(u, 130.0)
		if threat != null:
			_move_toward(u, Vector2(150, 360) if u["team"] == 0 else Vector2(1130, 360), dt)
			continue
		var node = _nearest_node(u)
		if node != null and u["pos"].distance_to(node["pos"]) > 46.0:
			_move_toward(u, node["pos"], dt)

func _nearest_node(u: Dictionary):
	var best = null
	var best_d := 1e9
	for n in nodes_res:
		if n["type"] == u["gather"] and (n["team"] == u["team"] or n["team"] == -1):
			var d: float = u["pos"].distance_to(n["pos"])
			if d < best_d:
				best_d = d
				best = n
	return best

func _update_queue(dt: float) -> void:
	if queue.is_empty():
		return
	# 各建筑并行训练（快节奏），队列里每项同时倒计时
	var done: Array = []
	for q in queue:
		q["left"] -= dt
		if q["left"] <= 0.0:
			done.append(q)
	for q in done:
		queue.erase(q)
		var type: String = q["type"]
		var need: String = {"worker": "townhall", "blade": "barracks", "spear": "barracks",
			"archer": "range", "cavalry": "stable", "ram": "workshop"}[type]
		var u := _add_unit(0, type, _building_pos(0, need) + Vector2(randf_range(-24, 24), randf_range(-10, 26)))
		if type == "worker":
			var counts := {"food": 0, "wood": 0, "copper": 0}
			for w in units:
				if w["team"] == 0 and w["type"] == "worker":
					counts[w["gather"]] = counts.get(w["gather"], 0) + 1
			var least := "food"
			for k in counts:
				var w: float = counts[k] / (2.0 if k == "food" else 1.0)
				var wl: float = counts[least] / (2.0 if least == "food" else 1.0)
				if w < wl: least = k
			u["gather"] = least

func _update_vein(dt: float) -> void:
	var mine := 0
	var theirs := 0
	for u in units:
		if u["type"] != "worker" and u["pos"].distance_to(VEIN_POS) < VEIN_RADIUS:
			if u["team"] == 0: mine += 1
			else: theirs += 1
	if mine > 0 and theirs == 0:
		var gain := 2.0 * dt * (2.0 if game_time >= 600.0 else 1.0)
		tianming = minf(tianming + gain, 60.0)
		warspirit = minf(warspirit + dt, 100.0)

func _check_timer_end() -> void:
	if game_time >= 720.0 and game_over == "":
		var mine := 0.0
		var theirs := 0.0
		for b in buildings:
			if b["type"] == "townhall":
				if b["team"] == 0: mine = b["hp"] / b["maxhp"]
				else: theirs = b["hp"] / b["maxhp"]
		game_over = "12分钟结算：" + ("胜利" if mine > theirs else "败北" if theirs > mine else "平局")
		_show_msg(game_over)

func _update_towers(dt: float) -> void:
	for b in buildings:
		if b["type"] not in ["tower", "townhall"] or b["hp"] <= 0:
			continue
		b["cd"] -= dt
		if b["cd"] > 0.0:
			continue
		var best = null
		var best_d := 175.0
		for u in units:
			if u["team"] != b["team"] and u["hp"] > 0:
				var d: float = b["pos"].distance_to(u["pos"])
				if d < best_d:
					best_d = d
					best = u
		if best != null:
			b["cd"] = 1.5
			effects.append({"kind": "shot", "from": b["pos"], "pos": best["pos"], "t": 0.15})
			_damage_unit(best, 12.0 if b["type"] == "tower" else 10.0, null)

func _move_toward(u: Dictionary, target: Vector2, dt: float) -> void:
	var d: Dictionary = UNIT[u["type"]]
	var sp: float = d["speed"]
	if u["team"] == 0:
		if drum_left > 0.0: sp *= 1.3
		if u["type"] == "cavalry" and mods.has("tang"): sp *= 1.1
	var dir: Vector2 = target - u["pos"]
	if dir.length() > 4.0:
		u["pos"] += dir.normalized() * minf(sp * dt, dir.length())
	u["pos"].x = clampf(u["pos"].x, 20.0, WORLD.x - 20.0)
	u["pos"].y = clampf(u["pos"].y, 70.0, WORLD.y - 130.0)

func _update_units(dt: float) -> void:
	if drum_left > 0.0:
		drum_left -= dt
	for u in units:
		if u["hp"] <= 0 or u["type"] == "worker":
			continue
		u["cd"] -= dt
		var d: Dictionary = UNIT[u["type"]]
		var rng: float = d["range"]
		if u["team"] == 0 and u["type"] == "archer" and mods.has("song"):
			rng += 25.0
		var aggro := 165.0 if (u["march"] or u["team"] == 1) else 150.0
		var enemy = _nearest_enemy(u, aggro)
		var target_building = null
		if enemy == null and (u["march"] or u["type"] == "ram"):
			target_building = _nearest_enemy_building(u)
		if enemy != null:
			var dist: float = u["pos"].distance_to(enemy["pos"])
			if dist > rng:
				_move_toward(u, enemy["pos"], dt)
			elif u["cd"] <= 0.0:
				u["cd"] = 1.0 / (1.25 if (u["team"] == 0 and drum_left > 0.0) else 1.0)
				var dmg: float = d["atk"] * _attack_mult(u["type"], enemy["type"], false)
				if u["team"] == 0 and age == 2: dmg *= 1.1
				if game_time >= 600.0: dmg *= 1.2
				if rng > 60.0:
					effects.append({"kind": "shot", "from": u["pos"], "pos": enemy["pos"], "t": 0.15})
				_damage_unit(enemy, dmg, u)
		elif target_building != null:
			var dist2: float = u["pos"].distance_to(target_building["pos"])
			if dist2 > rng + 46.0:
				_move_toward(u, target_building["pos"], dt)
			elif u["cd"] <= 0.0:
				u["cd"] = 1.2
				var dmg2: float = d["atk"] * _attack_mult(u["type"], "", true)
				if game_time >= 600.0: dmg2 *= 1.2
				_damage_building(target_building, dmg2)
		elif u["has_dest"]:
			if u["pos"].distance_to(u["dest"]) > 10.0:
				_move_toward(u, u["dest"], dt)
			else:
				u["has_dest"] = false
	# 简单分离，防重叠
	for i in units.size():
		for j in range(i + 1, units.size()):
			var a: Dictionary = units[i]
			var b: Dictionary = units[j]
			var diff: Vector2 = b["pos"] - a["pos"]
			var dist := diff.length()
			if dist > 0.1 and dist < 26.0:
				var push := diff.normalized() * (26.0 - dist) * 0.3
				a["pos"] -= push
				b["pos"] += push

# ---------- AI ----------
func _update_ai(dt: float) -> void:
	# AI 升朝
	if ai_age == 0 and game_time > 130.0:
		ai_age = 1
		_add_building(1, "stable", Vector2(1010, 150))
		_add_building(1, "workshop", Vector2(1010, 570))
	elif ai_age == 1 and game_time > 340.0:
		ai_age = 2
	# AI 出兵
	ai_train_t -= dt
	if ai_train_t <= 0.0:
		ai_train_t = 8.5
		var army := 0
		for u in units:
			if u["team"] == 1 and u["type"] != "worker":
				army += 1
		if army < mini(6 + int(game_time / 28.0), 24):
			var types := ["blade", "blade", "spear", "archer"]
			if ai_age >= 1:
				types += ["cavalry", "archer", "blade"]
				if army > 8 and randf() < 0.18:
					types = ["ram"]
			var t: String = types[randi() % types.size()]
			var cost: Dictionary = UNIT[t]["cost"]
			if _can_afford(cost, ai_res):
				_pay(cost, ai_res)
				var need: String = {"blade": "barracks", "spear": "barracks", "archer": "range",
					"cavalry": "stable", "ram": "workshop"}[t]
				_add_unit(1, t, _building_pos(1, need) + Vector2(randf_range(-24, 24), randf_range(-10, 26)))
	# AI 波次进攻：先抢龙脉，后总攻
	ai_wave_t -= dt
	if ai_wave_t <= 0.0:
		ai_wave_t = 30.0
		var dest := VEIN_POS if game_time < 240.0 else Vector2(220, 360)
		for u in units:
			if u["team"] == 1 and u["type"] != "worker":
				u["march"] = true
				u["dest"] = dest + Vector2(randf_range(-60, 60), randf_range(-80, 80))
				u["has_dest"] = true
		_show_msg("敌军来袭！")

# ---------- UI ----------
func _setup_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Label.new()
	hud.position = Vector2(14, 8)
	hud.add_theme_font_size_override("font_size", 24)
	layer.add_child(hud)
	msg_label = Label.new()
	msg_label.position = Vector2(14, 40)
	msg_label.add_theme_font_size_override("font_size", 20)
	msg_label.add_theme_color_override("font_color", Color(1, 0.9, 0.5))
	layer.add_child(msg_label)
	var row := HBoxContainer.new()
	row.position = Vector2(10, WORLD.y - 112)
	row.add_theme_constant_override("separation", 6)
	layer.add_child(row)
	var defs := [
		["worker", "民夫35粮"], ["blade", "刀盾"], ["spear", "长枪"], ["archer", "弓手"],
		["cavalry", "轻骑"], ["ram", "冲车"], ["age", "升朝"], ["drum", "战鼓"],
		["bolt", "天雷"], ["all", "全选"], ["charge", "冲锋"], ["speed", "速度x1"],
	]
	for d in defs:
		var b := Button.new()
		b.text = d[1]
		b.custom_minimum_size = Vector2(96, 46)
		b.add_theme_font_size_override("font_size", 20)
		var key: String = d[0]
		b.pressed.connect(func(): _on_button(key))
		row.add_child(b)
		buttons[key] = b
	var row2 := HBoxContainer.new()
	row2.position = Vector2(10, WORLD.y - 58)
	row2.add_theme_constant_override("separation", 6)
	layer.add_child(row2)
	for d in [["house", "民居45木"], ["barracks", "兵营"], ["range", "靶场"], ["stable", "马厩"], ["workshop", "工坊"], ["tower", "箭塔"]]:
		var b2 := Button.new()
		b2.text = "造" + d[1]
		b2.custom_minimum_size = Vector2(96, 44)
		b2.add_theme_font_size_override("font_size", 19)
		var key2: String = d[0]
		b2.pressed.connect(func(): build(key2))
		row2.add_child(b2)
		buttons["build_" + key2] = b2
	reform_box = HBoxContainer.new()
	reform_box.position = Vector2(240, 300)
	reform_box.add_theme_constant_override("separation", 12)
	layer.add_child(reform_box)
	_refresh_hud()

func _on_button(key: String) -> void:
	match key:
		"age": age_up()
		"drum": cast_drum()
		"bolt": cast_lightning()
		"all": select_all_army()
		"charge": charge()
		"speed":
			speed_mult = 2.0 if speed_mult == 1.0 else 1.0
			buttons["speed"].text = "速度x" + str(int(speed_mult))
		_: train(key)

func _refresh_reform_ui() -> void:
	for c in reform_box.get_children():
		c.queue_free()
	for r in reform_pending:
		var b := Button.new()
		b.text = r["name"] + "\n" + r["desc"]
		b.custom_minimum_size = Vector2(260, 84)
		b.add_theme_font_size_override("font_size", 20)
		var id: String = r["id"]
		b.pressed.connect(func(): pick_reform(id))
		reform_box.add_child(b)

func _show_msg(s: String) -> void:
	if msg_label:
		msg_label.text = s

func _refresh_hud() -> void:
	if not hud:
		return
	var mm := int(game_time) / 60
	var ss := int(game_time) % 60
	hud.text = "粮%d 木%d 铜%d | 人口%d/%d | %s | 天命%d/60 战意%d/100 | %02d:%02d%s" % [
		int(res["food"]), int(res["wood"]), int(res["copper"]), _pop_used(0), pop_cap,
		AGE_NAMES[age], int(tianming), int(warspirit), mm, ss,
		" 决战时刻!" if game_time >= 600.0 else ""]
	if game_over != "":
		hud.text += " | " + game_over

# ---------- 输入 ----------
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			drag_start = event.position
			dragging = true
		else:
			if dragging and event.position.distance_to(drag_start) > 40.0:
				_box_select(drag_start, event.position)
			else:
				_click(event.position)
			dragging = false
	if event is InputEventScreenTouch and event.pressed:
		_click(event.position)

func _box_select(a: Vector2, b: Vector2) -> void:
	var rect := Rect2(a, b - a).abs()
	selected.clear()
	for u in units:
		if u["team"] == 0 and u["type"] != "worker" and rect.has_point(u["pos"]):
			selected.append(u["id"])
	_show_msg("框选 " + str(selected.size()) + " 人")

func _click(pos: Vector2) -> void:
	# 点我方兵：选中同兵种全部
	for u in units:
		if u["team"] == 0 and u["type"] != "worker" and pos.distance_to(u["pos"]) < 30.0:
			selected.clear()
			for v in units:
				if v["team"] == 0 and v["type"] == u["type"]:
					selected.append(v["id"])
			_show_msg("选中" + UNIT[u["type"]]["name"] + " " + str(selected.size()) + " 人，点地面移动")
			return
	if selected.is_empty():
		select_all_army()
	var i := 0
	for u in units:
		if u["id"] in selected:
			u["dest"] = pos + Vector2((i % 5 - 2) * 34, (i / 5) * 34)
			u["has_dest"] = true
			u["march"] = true
			i += 1

# ---------- 绘制 ----------
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, WORLD), Color(0.16, 0.28, 0.16))
	for x in range(0, 1280, 80):
		draw_line(Vector2(x, 64), Vector2(x, WORLD.y - 120), Color(0, 0, 0, 0.08), 1.0)
	# 龙脉
	draw_circle(VEIN_POS, VEIN_RADIUS, Color(0.9, 0.75, 0.2, 0.18))
	draw_arc(VEIN_POS, VEIN_RADIUS, 0, TAU, 48, Color(0.95, 0.8, 0.25), 3.0)
	_draw_text(VEIN_POS + Vector2(-34, -VEIN_RADIUS - 8), "龙脉", 26, Color(1, 0.85, 0.3))
	# 资源点
	var res_color := {"food": Color(0.85, 0.7, 0.25), "wood": Color(0.2, 0.55, 0.25), "copper": Color(0.75, 0.45, 0.2)}
	var res_name := {"food": "粮", "wood": "木", "copper": "铜"}
	for n in nodes_res:
		draw_circle(n["pos"], 34, res_color[n["type"]])
		_draw_text(n["pos"] + Vector2(-13, 9), res_name[n["type"]], 26, Color.WHITE)
	# 建筑
	for b in buildings:
		var size: Vector2 = BUILDING[b["type"]]["size"]
		var col := Color(0.2, 0.45, 0.85) if b["team"] == 0 else Color(0.85, 0.25, 0.2)
		if b["hp"] <= 0:
			col = Color(0.3, 0.3, 0.3)
		draw_rect(Rect2(b["pos"] - size / 2, size), col)
		draw_rect(Rect2(b["pos"] - size / 2, size), Color(0, 0, 0, 0.5), false, 2.0)
		_draw_text(b["pos"] + Vector2(-26, 8), BUILDING[b["type"]]["name"], 22, Color.WHITE)
		_draw_hp(b["pos"] + Vector2(-size.x / 2, -size.y / 2 - 12), size.x, b["hp"] / b["maxhp"])
	# 单位
	for u in units:
		var col2 := Color(0.25, 0.55, 1.0) if u["team"] == 0 else Color(1.0, 0.35, 0.3)
		if u["type"] == "worker":
			col2 = col2.lightened(0.35)
		var r: float = UNIT[u["type"]]["r"]
		draw_circle(u["pos"], r, col2)
		if u["id"] in selected:
			draw_arc(u["pos"], r + 5, 0, TAU, 32, Color.WHITE, 2.5)
		_draw_text(u["pos"] + Vector2(-11, 8), UNIT[u["type"]]["letter"], 20, Color.WHITE)
		_draw_hp(u["pos"] + Vector2(-16, -r - 11), 32, u["hp"] / u["maxhp"])
	# 特效
	for e in effects:
		match e["kind"]:
			"shot":
				draw_line(e["from"], e["pos"], Color(1, 1, 0.6, 0.8), 2.0)
			"bolt":
				draw_circle(e["pos"], 110, Color(0.7, 0.85, 1, 0.35))
				draw_line(e["pos"] + Vector2(0, -260), e["pos"], Color(0.85, 0.92, 1), 6.0)
			"die":
				draw_circle(e["pos"], 18, Color(1, 1, 1, e["t"]))
			"boom":
				draw_circle(e["pos"], 60, Color(1, 0.6, 0.2, e["t"] * 0.7))

func _draw_hp(at: Vector2, w: float, frac: float) -> void:
	frac = clampf(frac, 0.0, 1.0)
	draw_rect(Rect2(at, Vector2(w, 6)), Color(0, 0, 0, 0.55))
	draw_rect(Rect2(at, Vector2(w * frac, 6)), Color(0.3, 0.9, 0.35) if frac > 0.35 else Color(0.95, 0.3, 0.25))

func _draw_text(at: Vector2, s: String, size: int, col: Color) -> void:
	draw_string(ThemeDB.fallback_font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
