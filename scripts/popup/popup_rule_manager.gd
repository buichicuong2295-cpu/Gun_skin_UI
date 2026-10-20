## PopupRuleManager — entry points of src/popup/PopupRuleManager.js used by ported features.
## Bankrupt flow: (offers by server popup ids) then gold support of the day (DailyModule) or the out-of-gold popup.
## TODO(GĐ3): _checkPopupBuy (offers by PopupID), the function queue / _beginPopupFlow, popupBankrupt _sessionCount,
##            setResourceId
class_name PopupRuleManager
extends RefCounted


## popupBankruptFromUserAction(ignorePopupOutOfGold): user tapped a "+gold" / bankrupt button
static func popupBankruptFromUserAction(ignorePopupOutOfGold: bool = false) -> void:
	_runPopupBankruptFlow(ignorePopupOutOfGold)


## popupBankrupt(ignorePopupOutOfGold): the game ran out of gold (spin / shoot without enough gold)
static func popupBankrupt(ignorePopupOutOfGold: bool = false) -> void:
	_runPopupBankruptFlow(ignorePopupOutOfGold)


static func _runPopupBankruptFlow(ignorePopupOutOfGold: bool) -> void:
	# TODO(GĐ3): _checkPopupBuy (starter / premium / inverse / onboard / 1st offers, piggy bank)
	_checkPopupSupportGold(ignorePopupOutOfGold)


## _checkPopupSupportGold: free gold of the day when there is some left, else the out-of-gold popup
static func _checkPopupSupportGold(ignorePopupOutOfGold: bool) -> void:
	if ignorePopupOutOfGold:
		return
	if DailyModule.getInstance().canReceiveGoldSupport():
		DailyModule.getInstance().sendDailySupportGold()
	else:
		PopupManager.showPopupOutOfGold()
