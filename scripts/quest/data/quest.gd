## Quest — ported from src/game/quest/data/Quest.js (+ QuestRewardItem.js as {"id", "amount"} dictionaries)
class_name Quest
extends RefCounted

var id := -111
var itemId := -111  # fish id (catch quests), gun power (gun quests) or ItemConstants.ITEM_ID
var actionId := -111  # QuestConstants.QUEST_ACTION
var type := -111  # QuestConstants.QUEST_TYPE
var status := -111  # QuestConstants.QUEST_STATUS
var currentProcess := -111
var totalProcess := -111
var listItems: Array = []  # {"id", "amount"} (QuestRewardItem)


func getId() -> int: return id
func getType() -> int: return type
func getStatus() -> int: return status
func getCurrentProcess() -> int: return currentProcess
func getTotalProcess() -> int: return totalProcess
func getActionId() -> int: return actionId
func getItemId() -> int: return itemId
func setId(v: int) -> void: id = v
func setType(v: int) -> void: type = v
func setStatus(v: int) -> void: status = v
func setCurrentProcess(v: int) -> void: currentProcess = v
func setTotalProcess(v: int) -> void: totalProcess = v
func setItemId(v: int) -> void: itemId = v
func setActionId(v: int) -> void: actionId = v


func getDescription() -> String:
	return QuestUtils.getQuestDescription(actionId, itemId, totalProcess)


func getIcon() -> String:
	return QuestUtils.getQuestIconByAction(actionId, itemId)


## getSprite: the quest icon on quest_n_icon_base.png (fit in 95 % of it, a gun quest's gun turned -45 degrees);
## the notification card's left picture (NotificationLayer.notifyQuestComplete). null without the base frame.
func getSprite() -> Control:
	var baseTex := ResMgr.getFrame("quest_n_icon_base.png")
	if baseTex == null:
		return null
	var sprite := TextureRect.new()
	sprite.name = "QuestSprite"
	sprite.texture = baseTex
	sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sprite.size = baseTex.get_size()
	var iconTex := ResMgr.getFrame(getIcon())
	if iconTex:
		var icon := TextureRect.new()
		icon.name = "icon"
		icon.texture = iconTex
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var isz := iconTex.get_size()
		icon.size = isz
		icon.pivot_offset = isz * 0.5
		icon.position = (sprite.size - isz) * 0.5
		icon.scale = Vector2.ONE * minf(sprite.size.x * 0.95 / isz.x, sprite.size.y * 0.95 / isz.y)
		if isGunQuest():
			icon.rotation_degrees = -45.0
		sprite.add_child(icon)
	return sprite


func isGunQuest() -> bool:
	return actionId == QuestConstants.QUEST_ACTION.GUN_CATCH


func isFinished() -> bool:
	return status == QuestConstants.QUEST_STATUS.FINISHED


func isSpecial() -> bool:
	return type == QuestConstants.QUEST_TYPE.SPECIAL


func getListItems() -> Array:
	return listItems


func getItems() -> Array:
	return listItems


func clearListItems() -> void:
	listItems = []


func getIndexOfItem(itemID: int) -> int:
	for i in listItems.size():
		if listItems[i]["id"] == itemID:
			return i
	return -111


func hasItem(itemID: int) -> bool:
	return getIndexOfItem(itemID) >= 0


func getItem(itemID: int) -> Variant:
	var i := getIndexOfItem(itemID)
	return listItems[i] if i >= 0 else null


func addItem(item: Dictionary) -> void:
	var i := getIndexOfItem(item["id"])
	if i >= 0:
		listItems[i] = item
	else:
		listItems.append(item)


func removeItem(itemID: int) -> bool:
	var i := getIndexOfItem(itemID)
	if i < 0:
		return false
	listItems.remove_at(i)
	return true


func isTooLongDescription() -> bool:
	return actionId == QuestConstants.QUEST_ACTION.GUN_CATCH and itemId >= 1000


func hasReward(itemID: int) -> Variant:
	return getItem(itemID)
