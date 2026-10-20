## Event30Utils — ported from src/game/event/event30/Event30Utils.js (+ Event30Constants.TokenResouces)
class_name Event30Utils
extends RefCounted

const IID := ItemConstants.ITEM_ID

## Event30Constants.TokenResouces (JS key spelling kept)
const TokenResouces := {
	21703: {"frame_fx": "event30_fx_gift_green.png", "color": Color("#06B721")},
	21704: {"frame_fx": "event30_fx_gift_blue.png", "color": Color("#1F93FF")},
	21705: {"frame_fx": "event30_fx_gift_violet.png", "color": Color("#9239FF")},
	21706: {"frame_fx": "event30_fx_gift_yellow.png", "color": Color("#FFE500")},
	21707: {"frame_fx": "event30_fx_gift_orange.png", "color": Color("#FF7710")},
	21708: {"frame_fx": "event30_fx_gift_red.png", "color": Color("#d91a26")},
}


static func getNormalTokenIds() -> Array:
	return [IID.EVENT_30_PRIVATE_TOKEN_1, IID.EVENT_30_PRIVATE_TOKEN_2, IID.EVENT_30_PRIVATE_TOKEN_3,
		IID.EVENT_30_PRIVATE_TOKEN_4]


static func getSpecialTokenIds() -> Array:
	return [IID.EVENT_30_PRIVATE_TOKEN_5, IID.EVENT_30_PRIVATE_TOKEN_6]


static func getMilestoneFxAnimationName(tokenId: int) -> String:
	return "vip" if getSpecialTokenIds().has(tokenId) else "normal"


## results: ica.proto.event30.ExchangeGiftResult[] {exchangedGiftId, multiplier} -> ItemGiftData[]
## (keeps first-seen order of item ids like the JS Map)
static func getTurnRewards(modeId: int, results: Array) -> Array:
	var array := []
	var rewards := {}
	var modeData := Event30Manager.getInstance().getData().getMode(modeId)
	if modeData:
		for result in results:
			if not result:
				continue
			var exchangeGift := modeData.getExchangeGiftById(int(result.get("exchangedGiftId", 0)))
			if not exchangeGift:
				continue
			for gift in exchangeGift.getRewards():
				var giftId: int = gift.getID()
				var giftAmount: float = gift.getAmount() * float(result.get("multiplier", 0))
				rewards[giftId] = rewards.get(giftId, 0.0) + giftAmount
		for giftId in rewards:
			array.append(ItemGiftData.create(giftId, rewards[giftId]))
	return array


static func getSubTokenAmount(gifts: Array) -> float:
	var amount := 0.0
	for gift in gifts:
		if gift and gift.getID() == IID.EVENT_30_SUB_TOKEN:
			amount += gift.getAmount()
	return amount
