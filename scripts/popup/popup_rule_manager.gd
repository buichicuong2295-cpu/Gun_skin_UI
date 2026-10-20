## PopupRuleManager — entry points of src/popup/PopupRuleManager.js used by ported features.
## The real flow (offer popups by PopupID, daily gold support, function queue) comes with the shop / offer port.
## TODO(GĐ3): _checkPopupBuy (offers by server popup ids), DailyModule gold support, _checkFuncsQueue, setResourceId
class_name PopupRuleManager
extends RefCounted


## popupBankruptFromUserAction(ignorePopupOutOfGold): user tapped a "+gold" / bankrupt button
static func popupBankruptFromUserAction(ignorePopupOutOfGold: bool = false) -> void:
	if ignorePopupOutOfGold:
		PopupManager.showPopupUnavailable()  # offers / shop not ported yet
		return
	PopupManager.showPopupOutOfGold()


## popupBankrupt(ignorePopupOutOfGold): the game ran out of gold (spin / shoot without enough gold)
static func popupBankrupt(ignorePopupOutOfGold: bool = false) -> void:
	if not ignorePopupOutOfGold:
		PopupManager.showPopupOutOfGold()
