## Event22Utils — ported from src/game/event/event22/Event22Utils.js (+ Event22Constants.js)
class_name Event22Utils
extends RefCounted

const IID := ItemConstants.ITEM_ID

## Event22Constants.MILESTONE_TYPE
const MILESTONE_TYPE := {NONE = 0, NORMAL = 1, VIP = 2, SPECIAL = 3}


## results: Event22NetworkHandler.ExchangeResult[] {exchangeGiftId, xValue} -> EventGiftData[] (first-seen id order)
static func getTurnRewards(modeId: int, results: Array) -> Array:
	var array := []
	var rewards := {}
	var modeData := Event22Data.getInstance().getMode(modeId)
	if modeData:
		for result in results:
			if not result:
				continue
			var exchangeGift := modeData.getExchangeGiftById(result.exchangeGiftId)
			if not exchangeGift:
				continue
			for gift in exchangeGift.getRewards():
				var giftId: int = gift.getID()
				rewards[giftId] = rewards.get(giftId, 0.0) + gift.getAmount() * result.xValue
		for giftId in rewards:
			array.append(EventGiftData.createWithData(giftId, rewards[giftId]))
	return array


static func getSubTokenAmount(gifts: Array) -> float:
	var amount := 0.0
	for gift in gifts:
		if gift and gift.getID() == IID.EVENT_22_SUB_TOKEN:
			amount += gift.getAmount()
	return amount


static func getNormalTokenIds() -> Array:
	return [IID.EVENT_22_PRIVATE_TOKEN_1, IID.EVENT_22_PRIVATE_TOKEN_2, IID.EVENT_22_PRIVATE_TOKEN_3,
		IID.EVENT_22_PRIVATE_TOKEN_4]


static func getSpecialTokenIds() -> Array:
	return [IID.EVENT_22_PRIVATE_TOKEN_5, IID.EVENT_22_PRIVATE_TOKEN_6]


## EventRewardUtils.formatItemCell + amount at y 25, 22 px, gold with a brown outline / shadow
static func formatItemCell(item: ItemCell, size = null) -> void:
	EventRewardUtils.formatItemCell(item, size)
	item.setAmountY(25)
	LabelStyle.setFontSize(item._txtAmount, 22)
	item._refitAmount()
	LabelStyle.setTextColor(item._txtAmount, Color("#FCCE00"))
	LabelStyle.enableOutline(item._txtAmount, Color("#562F1F"), 2)
	LabelStyle.enableShadow(item._txtAmount, Color("#562F1F"), Vector2(1, -1), 0)
