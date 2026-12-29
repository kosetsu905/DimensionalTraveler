extends RefCounted

const C = preload("res://six/catalog.gd")

# 键为原稿事件名及选项。未注明失败分支的随机检定，失败后封闭该选项，允许改选。
const RULES := {
	"文明的废墟A": {"dice": [1], "failure": true},
	"猛犸象墓场A": {"dice": [0], "failure": true},
	"猛犸象墓场B": {"min": [[0, 3]], "dice": [1]},
	"神秘图腾A": {"dice": [2], "failure": true},
	"神秘图腾B": {"min": [[1, 4]]},
	"深海的珍珠A": {"dice": [0], "failure": true},
	"与恐龙相遇A": {"dice": [0], "failure": true},
	"黑客攻击A": {"dice": [1]},
	"黑客攻击B": {"min": [[1, 3]]},
	"机械废墟回收A": {"min": [[1, 5]], "dice": [1]},
	"机械废墟回收B": {"min": [[1, 4]]},
	"异界避难所A": {"max": [[2, 3]]},
	"魔典的诱惑B": {"min": [[2, 7]]},
}


static func eligible(g, id: int, rule: Dictionary) -> bool:
	for pair in rule.get("min", []):
		if g.check_value(id, pair[0]) < pair[1]:
			return false
	for pair in rule.get("max", []):
		if g.check_value(id, pair[0]) > pair[1]:
			return false
	return true


static func options(g, id: int, card: int, failed := []) -> Array:
	var out := []
	var data := C.card(card)
	for i in data.options.size():
		var letter := char(65 + i)
		var key: String = data.name + letter
		var ok: bool = key not in failed and eligible(g, id, RULES.get(key, {}))
		var label: String = letter + "　" + data.options[i]
		if not ok:
			label = ("已失败 · " if key in failed else "条件不符 · ") + label
		out.append(g.option(label, key, "", ok))
	return out


static func run(g, id: int, card: int) -> void:
	var failed := []
	while true:
		var opts := options(g, id, card, failed)
		if not opts.any(func(o): return o.enabled):
			g.say("没有可执行的选项")
			return
		var key: String = await g.ask(id, C.title(card), opts, C.card(card).flavor, "event")
		if g.finished:
			return
		var rule: Dictionary = RULES.get(key, {})
		g.say("%s 选择 %s" % [g.players[id].name, key])
		var passed := true
		for stat in rule.get("dice", []):
			if not await g.random_check(id, stat):
				passed = false
				break
		if not passed and not rule.get("failure", false):
			failed.append(key)
			continue
		await effect(g, id, key, passed)
		return


static func effect(g, id: int, key: String, passed: bool) -> void:
	match key:
		"文明的废墟A":
			await g.hurt(id, 0, 1 if passed else 3)
			if passed:
				await g.reward(id, C.TREASURE)
			else:
				g.award(id, 2, 1)
		"文明的废墟B":
			await g.hurt(id, 0, 1)
			g.award(id, 1, 2)
		"猛犸象墓场A":
			await g.hurt(id, 0, g.roll(1, 2) if passed else 1)
			if passed:
				await g.collect(id, "象牙硬币")
			else:
				g.award(id, 0, 3)
		"猛犸象墓场B":
			await g.hurt(id, 0, 1)
			g.award(id, 2, 1)
		"猛犸象墓场C":
			g.award(id, 1, 1)
		"神秘图腾A":
			if passed:
				g.award(id, 6, 1)
				g.award(id, 1, 2)
			else:
				await g.hurt(id, 2, 1)
				await g.travel(id, C.MYST)
		"神秘图腾B":
			g.award(id, 1, 2)
		"神秘图腾C", "海上风暴A":
			await g.hurt(id, 0, 2)
			g.award(id, 1, 2)
		"坠落的陨石A":
			await g.hurt(id, 0, 3)
			g.award(id, 2, 1)
		"坠落的陨石B", "与恐龙相遇B":
			await g.hurt(id, 0, 1)
			g.award(id, 1, 1)
		"深海的珍珠A":
			await g.hurt(id, 0, 1 if passed else 3)
			g.award(id, 2 if passed else 1, 1 if passed else 2)
		"深海的珍珠B":
			await g.hurt(id, 0, 1)
			g.award(id, 0, g.roll(2, 6))
		"与恐龙相遇A":
			await g.hurt(id, 0, 2)
			g.award(id, 2 if passed else 1, 1)
		"海上风暴B":
			await g.hurt(id, 2, 3)
			g.award(id, 1, 2)
		"黑客攻击A", "机械废墟回收A":
			await g.hurt(id, 1, 1)
			g.award(id, 3, 3)
			if key == "机械废墟回收A":
				g.award(id, 4, 1)
		"黑客攻击B", "机械废墟回收C":
			g.award(id, 3, 1)
		"黑客攻击C":
			await g.hurt(id, 0, 1)
			await g.hurt(id, 2, 1)
			g.award(id, 3, 1)
		"机械废墟回收B":
			g.award(id, 4, 1)
			g.award(id, 0, 5)
		"异界避难所A":
			g.adjust(id, 2, 3)
		"异界避难所B":
			await g.hurt(id, 2, 1)
			g.award(id, 5, 3)
		"魔典的诱惑A":
			await g.hurt(id, 2, 2)
			g.award(id, 5, 8)
		"魔典的诱惑B":
			await g.hurt(id, 2, 1)
			g.award(id, 6, 1)
		"魔典的诱惑C":
			g.award(id, 0, 8)
		"魔典的诱惑D":
			g.award(id, 5, 1)
		_:
			assert(false, "缺少事件 " + key)
