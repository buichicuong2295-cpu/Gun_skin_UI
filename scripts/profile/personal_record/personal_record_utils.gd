## PersonalRecordUtils — ported from src/game/profile/personal-record/PersonalRecordUtils.js
## (+ PersonalRecordConstants.js): record ids, medal (bronze / silver / gold by level), images, star layout.
class_name PersonalRecordUtils
extends RefCounted

## PERSONAL_RECORD_CONSTANTS.ID
enum ID {
	NONE = 0, WIN_GOURD_CRAB = 1, WIN_FLIP_FISH = 2, WIN_RAPID_BINGO = 3, WIN_BASIC_SLOT = 4, CATCH_CRAB = 5,
	CATCH_THUNDER_CAT = 6, CATCH_DRAGON = 7, CATCH_TOAD = 8, CATCH_GENIUS_FISH = 9, CATCH_GOLD_MERMAID = 10,
	CATCH_PHOENIX = 11, CATCH_FOX = 12, LOGIN = 13, BANKRUPT = 14, BILLIONAIRE = 15, MILLIONAIRE = 16, BOMB = 17,
	HOPE_STAR = 18, DAILY_QUEST = 19, MUSSEL_CLAIM = 20, VIP_GOLD = 21, VIP_PLATINUM = 22, VIP_DIAMOND = 23,
	WIN_POKER = 24, USE_EVT_TICKETS = 25, CHAT = 26, EVT15_CLAIM = 27, CATCH_PIRANHA = 28, CATCH_LION = 29,
	CATCH_WHEEL_BOSS = 30, BUY_SKIN = 31, MINIGAME_ALL_IN = 32, GUILD_LEAGUE = 33, KING_OF_SEA = 34,
	CATCH_METAL_DRAGON = 35, CATCH_WOOD_DRAGON = 36, CATCH_WATER_DRAGON = 37, CATCH_FIRE_DRAGON = 38,
	CATCH_EARTH_DRAGON = 39, BIGGEST_BOSS_GOLD = 40, CATCH_DIVINE_JELLYFISH = 41,
}

const IDS_NOTIFY_1ST_LOGIN := [13, 15, 16]  # LOGIN, BILLIONAIRE, MILLIONAIRE

const MEDAL_BRONZE := 1
const MEDAL_SILVER := 2
const MEDAL_GOLD := 3

## star positions (fractions of the medal, Cocos y up) and scales per medal
const STARS := {
	1: [[Vector2(0.5, 0.1443), 1.0], [Vector2(0.29, 0.24), 0.85], [Vector2(0.71, 0.24), 0.85]],
	2: [[Vector2(0.4917, 0.1631), 1.0], [Vector2(0.3, 0.28), 0.85], [Vector2(0.7, 0.28), 0.85]],
	3: [[Vector2(0.5, 0.2), 1.0], [Vector2(0.33, 0.315), 0.8], [Vector2(0.67, 0.315), 0.85]],
}


static func getRecordTitle(id: int, _level: int = 0) -> String:
	return Localization.text("txt_personal_record_title_" + str(id))


static func getRecordImage(id: int) -> String:
	return "personal_record_icon_" + str(id) + ".png"


static func getMedalImage(medal: int) -> String:
	return "PersonalRecordMedal_%d.png" % (medal if medal in [1, 2, 3] else 1)


static func getMarkImage(medal: int) -> String:
	return "record_mark_%d.png" % (medal if medal in [1, 2, 3] else 1)


static func getMarkTextColor(medal: int) -> Color:
	match medal:
		MEDAL_SILVER:
			return Color("#612d07")
		MEDAL_GOLD:
			return Color("#1f0744")
	return Color("#442207")


static func getStarImage(medal: int) -> String:
	if medal in [1, 2, 3]:
		return "PersonalRecordStar_%d.png" % medal
	return "PersonalRecordMedal_1.png"


## 1-3 bronze, 4-6 silver, 7-9 gold (<= 0 bronze, > 9 gold)
static func getMedalLevel(level: int) -> int:
	if level <= 3:
		return MEDAL_BRONZE
	if level <= 6:
		return MEDAL_SILVER
	return MEDAL_GOLD


static func isShowDefault(id: int) -> bool:
	return id == ID.KING_OF_SEA


## ItemUtils.getAttributesText(attributes): one line per non-zero attribute ({type, value})
static func getAttributesText(attributes: Array) -> String:
	var lines := []
	for a in attributes:
		var s := InventoryUtils.getAttributeText(a["type"], a["value"])
		if s != "":
			lines.append(s)
	return "\n".join(lines)


## PersonalRecordUtils.runActionShow(widget): pop in, stay 2 s, shrink away, removed
static func runActionShow(widget: CanvasItem) -> void:
	var s: Vector2 = widget.scale
	widget.scale = Vector2.ZERO
	widget.modulate.a = 0
	var t := widget.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(widget, "scale", s * 1.25, 0.3)
	t.parallel().tween_property(widget, "modulate:a", 1.0, 0.45)
	t.tween_property(widget, "scale", s, 0.15)
	t.tween_interval(2)
	t.tween_property(widget, "scale", Vector2.ZERO, 0.25)
	t.parallel().tween_property(widget, "modulate:a", 0.0, 0.25)
	t.tween_callback(widget.queue_free)


## meow.utils.layoutGrid in Godot space: rows of maxCol centred on centre (each row centred), first row on top;
## nodes are positioned by their origin
static func layoutGrid(nodes: Array, centre: Vector2, dx: float, dy: float, maxCol: int) -> void:
	var nRow := ceili(float(nodes.size()) / maxCol)
	var yFirst := centre.y - (nRow - 1) / 2.0 * dy
	for r in nRow:
		var from := r * maxCol
		var n := mini(maxCol, nodes.size() - from)
		var xFirst := centre.x - (n - 1) * dx * 0.5
		for i in n:
			nodes[from + i].position = Vector2(xFirst + dx * i, yFirst + r * dy)
