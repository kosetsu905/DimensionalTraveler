extends RefCounted

# 每个对局场景独立持有。房主保存可补发的序列，所有人（包括房主）按序接收。
const PAGE_BYTES := 16384
const REQUEST_LIMIT := 32

var pages := []
var entries := {}
var cursor := 0
var goal := 0
var waiting := {}
var _partial := PackedByteArray()
var _replay := false
var _requested := 0
var _retry_at := 0


func publish(journal) -> int:
	var first := pages.size() + 1
	if journal.dirty.is_empty():
		return first
	var edits := []
	for id in journal.dirty:
		edits.append(journal.entries[id])
	journal.dirty.clear()
	# 保存本次快照的不可变字节，避免稍后改选时篡改已经发出的内容。
	var encoded := var_to_bytes(edits)
	for start in range(0, encoded.size(), PAGE_BYTES):
		var last := mini(start + PAGE_BYTES, encoded.size())
		pages.append({"seq":pages.size() + 1, "final":last == encoded.size(), "bytes":encoded.slice(start, last)})
	journal.sequence = pages.size()
	return first


# 只接受本局房主的页。状态快照可以跳过旧版本，历史必须逐页补齐。
func receive(page: Dictionary, replay: bool) -> Dictionary:
	if not page.is_empty():
		if not page.get("seq") is int or not page.get("final") is bool or not page.get("bytes") is PackedByteArray:
			return {}
		if page.seq > cursor and page.bytes.size() <= PAGE_BYTES and not waiting.has(page.seq):
			waiting[page.seq] = {"page":page, "replay":replay}
	var changed := {}
	while cursor < goal and waiting.has(cursor + 1):
		var packet: Dictionary = waiting[cursor + 1]
		cursor += 1
		waiting.erase(cursor)
		_partial.append_array(packet.page.bytes)
		_replay = _replay or packet.replay
		if not packet.page.final:
			continue
		var edits = bytes_to_var(_partial)
		_partial.clear()
		if edits is Array:
			for entry in edits:
				if entry is Dictionary and entry.get("id") is int and entry.id > 0:
					entries[entry.id] = entry
					changed[entry.id] = not _replay
		_replay = false
	return changed


func request(now: int) -> Dictionary:
	if cursor >= goal or (_requested > cursor and now < _retry_at):
		return {}
	_requested = mini(cursor + REQUEST_LIMIT, goal)
	for i in range(cursor + 1, _requested + 1):
		if waiting.has(i):
			_requested = i - 1
			break
	_retry_at = now + 1500
	return {"kind":"history_request", "first":cursor + 1, "last":_requested}
