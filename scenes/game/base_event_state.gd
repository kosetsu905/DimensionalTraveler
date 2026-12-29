class_name BaseEventState
extends RefCounted

# 牌面为只读资源。每局只在房主端复制和洗切抽牌数组。
const Effect = BaseEventStats.Effect
const LAST_ROUND := 6
const COPIES := {Effect.BONUS: 2, Effect.LEISURE: 1, Effect.CLEARANCE: 1, Effect.AROMA: 1}

var history := {}  # 轮次 -> 已揭示的牌，允许同名牌出现在不同轮
var active := {}   # 效果 -> 在场的持续牌
var _catalog := {}
var _remaining := {}
var _deck := CardPile.new()
var _drawn := {}
var _pending := {}


func setup(source: CardPile, is_host: bool) -> String:
	if source == null:
		return "未配置休息牌堆"
	var counts := {}
	for card in source.cards:
		if not card is BaseEventStats:
			return "休息牌堆包含无效的基地事件：" + source.resource_path
		var event := card as BaseEventStats
		if event.id <= 0 or event.amount <= 0 or not COPIES.has(event.effect):
			return "基地事件配置无效：" + event.resource_path
		if _catalog.has(event.id) and _catalog[event.id] != event:
			return "基地事件编号 %d 冲突：%s 和 %s" % [event.id, _catalog[event.id].resource_path, event.resource_path]
		_catalog[event.id] = event
		counts[event.effect] = counts.get(event.effect, 0) + 1
		_remaining[event.id] = _remaining.get(event.id, 0) + 1
	if counts != COPIES or _catalog.size() != COPIES.size():
		return "%s 需要 2 张奖金发放，休闲时光、清仓大甩卖和放松香氛各 1 张" % source.resource_path
	if is_host:
		_deck.cards.assign(source.cards)
		_deck.shuffle()
	return ""


func draw_for_round(round_no: int) -> int:
	if _drawn.has(round_no):
		return _drawn[round_no]
	if round_no != _drawn.size() + 2 or round_no > LAST_ROUND or _deck.empty():
		return -1
	var card := _deck.draw_card()
	_drawn[round_no] = card.id
	return card.id


# 翻牌消息可能早于上一回合的最后一次操作。这里只登记，不立即改变局面。
func receive_reveal(round_no: int, card_id: int) -> String:
	if round_no < 2 or round_no > LAST_ROUND or not _catalog.has(card_id):
		return "未知的基地事件或轮次（%d，%d）" % [round_no, card_id]
	var previous: BaseEventStats = history.get(round_no, _pending.get(round_no))
	if previous != null:
		if previous.id == card_id:
			return ""
		return "第 %d 轮的基地事件不一致" % round_no
	if _remaining[card_id] <= 0:
		return "基地事件张数异常：" + _catalog[card_id].name
	_remaining[card_id] -= 1
	_pending[round_no] = _catalog[card_id]
	return ""


func resolve_round(round_no: int, characters: Dictionary) -> BaseEventStats:
	if round_no != history.size() + 2 or not _pending.has(round_no):
		return null
	var event: BaseEventStats = _pending[round_no]
	_pending.erase(round_no)
	history[round_no] = event
	if event.effect == Effect.BONUS:
		for character in characters.values():
			character.change_currency(event.amount)
	else:
		active[event.effect] = event
	return event


func sub_action_limit() -> int:
	return 3 + (active[Effect.LEISURE].amount if active.has(Effect.LEISURE) else 0)


func currency_divisor() -> int:
	return active[Effect.CLEARANCE].amount if active.has(Effect.CLEARANCE) else 1


func recover_at_base(character: CharacterStats) -> Vector3i:
	if character.plane != CharacterStats.PlaneType.SANCTUARY or not active.has(Effect.AROMA):
		return Vector3i.ZERO
	var amount: int = active[Effect.AROMA].amount
	var before := Vector3i(character.Str_current, character.Int_current, character.Wil_current)
	character.change_str_current(amount)
	character.change_int_current(amount)
	character.change_wil_current(amount)
	return Vector3i(character.Str_current, character.Int_current, character.Wil_current) - before
