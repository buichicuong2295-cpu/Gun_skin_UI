## Event27Data — ported from src/game/event/event27/data/Event27Data.js (+ Event27CharacterData, Event27ChestData,
## Event27MapData / Event27BubbleData as inner classes; the grand prize is EventGrandPrizeData / EventMilestoneData
## like Event27GrandPrizeData.js). Also Event32 (the Samurai theme of the same event).
class_name Event27Data
extends RootEventData

## ica.proto.event27.Theme
const THEME := {HappyShark = 0, Galaxy = 1, Samurai = 2}
## ica.proto.event27.BubbleType
const BUBBLE_TYPE := {Normal = 0, Golden = 1}

var _character: CharacterData = null
var _grandPrize: EventGrandPrizeData = null
var _map: MapData = null
var _chests: Array = []  # ChestData[]
var _buttons: Array = []  # int[]
var _theme: int = THEME.Galaxy


func clearLogin() -> void:
	super()
	_reset()


func _reset() -> void:
	setEnabled(false)
	_map = null
	_character = null
	_grandPrize = null
	_chests = []
	_buttons = []
	_theme = THEME.Galaxy


func setCharacter(v: CharacterData) -> void: _character = v
func getCharacter() -> CharacterData: return _character
func setGrandPrize(v: EventGrandPrizeData) -> void: _grandPrize = v
func getGrandPrize() -> EventGrandPrizeData: return _grandPrize
func setChests(v: Array) -> void: _chests = v
func getChests() -> Array: return _chests
func setMap(v: MapData) -> void: _map = v
func getMap() -> MapData: return _map
func setTheme(v: int) -> void: _theme = v
func getTheme() -> int: return _theme
func setButtons(v: Array) -> void: _buttons = v
func getButtons() -> Array: return _buttons


func hasReddot() -> bool:
	return _token > 0


func hasItem(itemId: int = 0) -> bool:
	if _grandPrize:
		for ms in _grandPrize.getMilestones():
			if ms and ms.hasItem(itemId):
				return true
	for chest in _chests:
		if chest and chest.hasItem(itemId):
			return true
	return false


## Event27GrandPrizeData.createFromProtobuf (milestones: RewardMilestoneInfo {id, requireAccumulate, rewards})
static func grandPrizeFromProtobuf(info: Dictionary) -> EventGrandPrizeData:
	var gp := EventGrandPrizeData.new()
	gp.setCurrentAccumulate(float(info.get("currentAccumulate", 0)))
	var ms := []
	for m in info.get("milestones", []):
		var d := EventMilestoneData.new()
		d.setID(int(m.get("id", 0)))
		d.setAccumulate(float(m.get("requireAccumulate", 0)))
		d.setGifts(EventGiftData.readArrayProto(m.get("rewards", [])))
		ms.append(d)
	gp.setMilestones(ms)
	return gp


# ──────────────────────── Event27CharacterData ────────────────────────

class CharacterData extends RefCounted:
	var _currentIndex := 0
	func getCurrentIndex() -> int: return _currentIndex
	func setCurrentIndex(v: int) -> void: _currentIndex = v

	static func createFromProtobuf(info: Dictionary) -> CharacterData:
		var c := CharacterData.new()
		c.setCurrentIndex(int(info.get("currentIndex", 0)))
		return c


# ──────────────────────── Event27ChestData ────────────────────────

class ChestData extends RefCounted:
	var _chestId := 0
	var _currentAccumulate: float = 0
	var _requiredAccumulate: float = 0
	var _gifts: Array = []  # ItemGiftData[]

	func getChestId() -> int: return _chestId
	func setChestId(v: int) -> void: _chestId = v
	func getCurrentAccumulate() -> float: return _currentAccumulate
	func setCurrentAccumulate(v: float) -> void: _currentAccumulate = v
	func getRequiredAccumulate() -> float: return _requiredAccumulate
	func setRequiredAccumulate(v: float) -> void: _requiredAccumulate = v
	func getGifts() -> Array: return _gifts
	func setGifts(v: Array) -> void: _gifts = v

	func hasItem(itemId: int) -> bool:
		return _gifts.any(func(g): return g.getID() == itemId)

	## ChestInfo {id, currentAccumulate, requireAccumulate, rewards}
	static func createFromProtobuf(info: Dictionary) -> ChestData:
		var c := ChestData.new()
		c.setChestId(int(info.get("id", 0)))
		c.setCurrentAccumulate(float(info.get("currentAccumulate", 0)))
		c.setRequiredAccumulate(float(info.get("requireAccumulate", 0)))
		var gifts := []
		for r in info.get("rewards", []):
			gifts.append(ItemGiftData.create(int(r.get("itemId", 0)), float(r.get("amount", 0))))
		c.setGifts(gifts)
		return c

	static func createListFromProtobuf(infos: Array) -> Array:
		return infos.map(func(i): return ChestData.createFromProtobuf(i))


# ──────────────────────── Event27MapData / Event27BubbleData ────────────────────────

class BubbleData extends RefCounted:
	var _id := 0
	var _type: int = BUBBLE_TYPE.Normal
	var _itemId := 0
	var _itemAmount: float = 0

	func setItemId(v: int) -> void: _itemId = v
	func getItemId() -> int: return _itemId
	func setItemAmount(v: float) -> void: _itemAmount = v
	func getItemAmount() -> float: return _itemAmount
	func setId(v: int) -> void: _id = v
	func getId() -> int: return _id
	func setType(v: int) -> void: _type = v
	func getType() -> int: return _type

	## BubbleInfo {id, type, item: DataGift}
	static func createFromProtobuf(info: Dictionary) -> BubbleData:
		var b := BubbleData.new()
		b.setId(int(info.get("id", 0)))
		b.setType(int(info.get("type", 0)))
		var item: Dictionary = info.get("item", {}) if info.get("item") is Dictionary else {}
		b.setItemId(int(item.get("itemId", 0)))
		b.setItemAmount(float(item.get("amount", 0)))
		return b


class MapData extends RefCounted:
	var _nRow := 0
	var _nColumn := 0
	var _bubbles: Array = []  # BubbleData[]

	func setRow(v: int) -> void: _nRow = v
	func getRow() -> int: return _nRow
	func setColumn(v: int) -> void: _nColumn = v
	func getColumn() -> int: return _nColumn
	func setBubbles(v: Array) -> void: _bubbles = v
	func getBubbles() -> Array: return _bubbles

	## MapInfo {row, column, bubbles}
	static func createFromProtobuf(info: Dictionary) -> MapData:
		var m := MapData.new()
		m.setRow(int(info.get("row", 0)))
		m.setColumn(int(info.get("column", 0)))
		m.setBubbles(info.get("bubbles", []).map(func(b): return BubbleData.createFromProtobuf(b)))
		return m
