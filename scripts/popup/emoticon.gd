## Emoticon — ported from src/popup/Emoticon.js (emoticon.random(group) -> "emo_N.png")
class_name Emoticon
extends RefCounted

const GROUP_POSITIVE := 1
const GROUP_NEGATIVE := -1
const LIST_POSITIVE := [2, 5, 7, 8, 13]
const LIST_NEGATIVE := [1, 3, 4, 6, 9, 10, 11, 12, 14, 15, 16]


static func random(group: int = GROUP_POSITIVE) -> String:
	var arr: Array = getList(group)
	return "emo_%d.png" % arr[randi_range(0, arr.size() - 1)]


static func getList(group: int = GROUP_POSITIVE) -> Array:
	return LIST_POSITIVE if group == GROUP_POSITIVE else LIST_NEGATIVE
