## FreeItemTrialUIUtils — ported from src/game/room/ui/gui/FreeItemTrialUIUtils.js: the localization keys of the free
## item trial popups and the item they show (the popup art has one item slot: the first configured free item).
class_name FreeItemTrialUIUtils
extends RefCounted

const TEXT_KEY := {
	"HEADER": "txt_free_item_trial_header",
	"TITLE": "txt_free_item_trial_title",
	"DESCRIPTION": "txt_free_item_trial_description",
	"GUN_FORMAT": "txt_free_item_trial_gun_format",
	"DURATION_FORMAT": "txt_free_item_trial_duration_format",
	"DISMISS_CONFIRM": "txt_free_item_trial_dismiss_confirm",
	"LEAVE_WARNING": "txt_free_item_trial_leave_warning",
}


## getFirstFreeItemId(trial): 0 when none
static func getFirstFreeItemId(trial) -> int:
	var ids: Array = trial.get("freeItemIds", []) if trial is Dictionary else []
	return int(ids[0]) if ids.size() > 0 else 0


## GameUtils.setItemIcon(image, itemId): the item config icon, the image keeps its size (setImageTexture)
static func setItemIcon(image: Control, itemId: int) -> void:
	if image == null or itemId == 0:
		return
	var config := ItemsManager.getInstance().getItemConfig(itemId)
	if config == null:
		return
	UIUtils.loadTexture(image, config.getIcon())


## StrUtils.capitalizeFirst
static func capitalizeFirst(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1) if text.length() > 0 else text


## the named node inside a nested (instanced) layout
static func find(root: Node, nodeName: String) -> Node:
	return root.find_child(nodeName, true, false) if root else null
