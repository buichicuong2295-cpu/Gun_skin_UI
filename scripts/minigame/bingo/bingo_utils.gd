## BingoUtils — ported from src/game/mini-game/menu/bingo/BingoUtils.js (singleton -> statics)
## Icons, which dish slots (of 5) show the ticket's numbers, ticket colours, number / "kinh" sounds, mermaid emoticons.
## The cc action builders (callout / emo / text effects) are tweens in BingoScene; playAnimJump is only referenced
## from commented-out JS code and is not ported.
class_name BingoUtils
extends RefCounted

## BingoConstant.COLORS[i].status
static var _colorTaken: Array = []


static func getIconName() -> String:
	return "common_gold.png"


static func getIconInteractName() -> String:
	return "common_small_ring.png"


static func getTextInteract() -> String:
	return Localization.text("txt_item_ring")


static func getIconScale() -> float:
	return 0.6


## amount slots out of 5: 1 -> a random one, 5 -> all, else distinct random ones (shuffled)
static func getIndexBox(amount: int) -> Array:
	var check := [false, false, false, false, false]
	var arr: Array = []
	if amount == 1:
		arr.append(randi() % 5)
	elif amount == 5:
		arr = [0, 1, 2, 3, 4]
	else:
		while arr.size() != amount and amount < 5:
			var index := randi() % 5
			if not check[index]:
				check[index] = true
				arr.append(index)
		sortListNumberBingo(arr)
	return arr


## createEmptyBingoBox: number -> dish slot (JS: an array of -1 indexed by the number)
static func createEmptyBingoBox() -> Dictionary:
	return {}


## the two tickets hold the same numbers (order does not matter: BingoTicket.setValue shuffles them on every set)
static func isSameTicketNumbers(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	var x := a.duplicate()
	var y := b.duplicate()
	x.sort()
	y.sort()
	return x == y


## server now (s): the round times (BINGO_STATUS beginTime) are server time, the device clock can be off by minutes
static func getServerNowSec() -> float:
	var system := SystemModule.getInstance()
	if system.timeServer > 0:
		return system.getTimeServer() / 1000.0
	return Time.get_unix_time_from_system()


## ArrayUtil.shuffle (in place)
static func sortListNumberBingo(list: Array) -> void:
	list.shuffle()


static func getColor() -> Dictionary:
	if _colorTaken.size() != BingoConstant.COLORS.size():
		resetColors()
	var index := randi() % BingoConstant.COLORS.size()
	var guard := 0
	while _colorTaken[index] and guard < 1000:
		index = randi() % BingoConstant.AMOUNT_COLOR
		guard += 1
	_colorTaken[index] = true
	return BingoConstant.COLORS[index]


static func resetColors() -> void:
	_colorTaken = []
	for i in BingoConstant.COLORS.size():
		_colorTaken.append(false)


static func resetColor(index: int) -> void:
	if index >= 0 and index < _colorTaken.size():
		_colorTaken[index] = false


static func getSoundNumber(number: int) -> String:
	return (SoundEffects as Script).get_script_constant_map().get("bingo_number_%d" % number, "")


static func getSoundKinh() -> String:
	return SoundEffects.bingo_kinh_ne if (randi() % 10) % 2 == 0 else SoundEffects.bingo_kinh_roi


static func playSoundCalls(number: int) -> void:
	var s := getSoundNumber(number)
	if s != "":
		Sound.playSoundEffect(s)


static func isMermaidEmo(filename: String) -> bool:
	return filename in ["emo_18.png", "emo_19.png", "emo_20.png", "emo_21.png", "emo_22.png", "emo_23.png"]


static func getImgDish(number: int) -> String:
	return "hotpot_element_%d.png" % number
