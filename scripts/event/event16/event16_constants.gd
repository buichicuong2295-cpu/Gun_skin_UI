## Event16Constants — src/game/event/event16/Event16Constants.js + Event16Utils.js: the festival fruits event (catch the
## festival fish / bosses in the room -> fruits by gun power, exchange fruit sets for rewards). Themes re-skin the
## event (fruit, xmas, tet, ...) — the server picks one with CONSTANTS EVENT16_THEME.
class_name Event16Constants
extends RefCounted

## Event16FruitId
const FRUIT_IDS := [20802, 20803, 20804, 20805, 20806]  # BANANA, POMEGRANATE, GRAPE, KIWI, PEACH

## Event16ExchangeReturnCode
const EXCHANGE := {SUCCESS = 1, FAILED = -1, FAILED_HARASS = -2, NOT_ENOUGH_FRUIT = -3, WRONG_EXCHANGE_ID = -4}

## Event16ThemeId
const THEME := {FRUIT = 0, XMAS = 1, TET = 2, WOMAN = 3, LABOUR = 4, SUMMER = 5, MID_AUTUMN = 6, HALLOWEEN = 7,
	FALL = 8, LOVE = 9, QIXI_FESTIVAL = 10, LAC_VIET = 11, BLACK_FRIDAY = 12}


## Event16Utils.isFruitId
static func isFruitId(itemId: int) -> bool:
	return itemId in FRUIT_IDS


## Event16Utils.getFruitImageFromId: "fruit_icon_<id>.png" (in the theme sheet); the basket: its item image
static func getFruitImageFromId(fruitId: int) -> String:
	if isFruitId(fruitId):
		return "fruit_icon_%d.png" % fruitId
	if fruitId == ItemConstants.ITEM_ID.EVENT16_FRUIT_BASKET:
		return ItemUtils.getItemImage(fruitId)
	return ""
