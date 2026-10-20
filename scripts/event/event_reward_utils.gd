## EventRewardUtils — ported from src/game/event/EventRewardUtils.js (generic reward/gift helpers for events)
class_name EventRewardUtils
extends RefCounted


## EventGiftData[] -> RewardItemData[]
static func convertEventGiftDataToRewardItemData(gifts: Array) -> Array:
	var rewards := []
	for gift in gifts:
		rewards.append(RewardItemData.createWithData(gift.getID(), gift.getAmount()))
	return rewards


## ItemGiftData[] -> RewardItemData[]
static func convertItemGiftDataToRewardItemData(gifts: Array) -> Array:
	return convertEventGiftDataToRewardItemData(gifts)


## merges same-id rewards (mutates the first of each id, like JS)
static func collapseGifts(rewards: Array) -> Array:
	var newRewards := []
	for gift_1 in rewards:
		var hasItem := false
		for gift_2 in newRewards:
			if gift_1.getID() == gift_2.getID():
				gift_2.setAmount(gift_2.getAmount() + gift_1.getAmount())
				hasItem = true
				break
		if not hasItem:
			newRewards.append(gift_1)
	return newRewards


## icon fitted in `size` (60 x 60 by default), amount under it with the purple outline
static func formatItemCell(item: ItemCell, size = null) -> void:
	if not item:
		return
	item.setAlignVerticalCenter()
	item._imgItem.scale = Vector2.ONE
	var targetSize: Vector2 = size if size is Vector2 else Vector2(60, 60)
	var currentSize := item.getImgItemSize()
	var s: float = min(targetSize.x / currentSize.x, targetSize.y / currentSize.y)
	item._imgItem.scale = Vector2(s, s)
	item._imgBgr.scale = Vector2.ONE * (s * 0.7 / 0.35)
	LabelStyle.enableOutline(item._txtAmount, Color("#5A0667"), 2)
	LabelStyle.enableShadow(item._txtAmount, Color("#5A0667"), Vector2(1, -1), 0)
