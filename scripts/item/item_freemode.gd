## ItemFreemode — src/game/item/data/action/ItemFreemode.js + its subclasses (ItemFreeze, ItemTracker, ItemSpeedUp,
## ItemX2Exp, ItemAntiBomb, ItemDefrost, ItemBuff25/50/100, ItemBombSmall/Super, ItemSummonBoss) as one static helper
## keyed by item id: what happens on the room when an item starts / ends / its cooldown ends.
class_name ItemFreemode
extends RefCounted

const ID := ItemConstants.ITEM_ID
const BUFFS := [ID.BUFF_25, ID.BUFF_50, ID.BUFF_100, ID.SPEED_UP]


## items greyed out while this one is in use
static func getListItemNotUseSimutaneously(itemId: int) -> Array:
	match itemId:
		ID.BUFF_25, ID.BUFF_50, ID.BUFF_100, ID.SPEED_UP:
			return BUFFS.duplicate()
		ID.BOMB, ID.BOMB_5:
			return [ID.BOMB, ID.BOMB_5]
		ID.SUMMON_BOSS:
			return []
	return [itemId]


static func showEffectWhenUsing(itemId: int, userId: int, room: RoomScene) -> void:
	var user := room.getUserById(userId)
	match itemId:
		ID.ANTI_BOMB:
			if user:
				user.setUsingItem(itemId, true)
				user._addIconAntiBombCoolDown()
		ID.BUFF_25, ID.BUFF_50, ID.BUFF_100:
			if user:
				user.startUsingItemBuff()
				user.haveBuffGold = true
		ID.DEFROST:
			if room.isFreeze:
				room.setDTimeFreeze()
				room.defrost(userId)
		ID.FREEZE:
			room.freeze(LobbyModule.getInstance().getInventoryItem(itemId).get("time", 0))
			room.addEmoFreeze(userId)
		ID.SPEED_UP:
			if user:
				user.setUsingItem(itemId, true)
		ID.TRACKER:
			room.activeHongTam(userId, LobbyModule.getInstance().getInventoryItem(itemId).get("time", 0))
		ID.X2EXP:
			if user:
				user.setUsingItem(itemId, true)
				user._addIconX2CoolDown()


static func whenFinishUsing(itemId: int, userId: int, room: RoomScene) -> void:
	var user := room.getUserById(userId)
	var isMe := userId == room.myUserId
	var list := room.guiSkillItemList
	match itemId:
		ID.ANTI_BOMB:
			if user:
				user.setUsingItem(itemId, false)
				user.removeIconAntiBomb()
			if isMe and list:
				list.EnableItem(itemId, true)
				list.coolDown(itemId)
		ID.BUFF_25, ID.BUFF_50, ID.BUFF_100:
			if user:
				user.stopUsingItemBuff()
			if isMe:
				room.checkToUnlockBuffItems()
				list.coolDown(itemId)
		ID.DEFROST:
			if isMe and list:
				list.EnableItem(itemId, true)
				list.coolDown(itemId)
		ID.FREEZE:
			if user:
				user.setUsingItem(itemId, false)
			if isMe:
				list.coolDown(itemId)
				whenFinishCountdown(itemId)
			if room.isFreeze:
				room.setDTimeFreeze()
				room.unFreeze()
		ID.SPEED_UP:
			if user:
				user.setUsingItem(itemId, false)
			if isMe:
				room.checkToUnlockBuffItems()
				list.coolDown(itemId)
				whenFinishCountdown(itemId)
		ID.TRACKER:
			room.deactiveHongTam(userId)
			if isMe and list:
				list.EnableItem(itemId, true)
				list.coolDown(itemId)
				whenFinishCountdown(itemId)
		ID.X2EXP:
			if user:
				user.setUsingItem(itemId, false)
				user.removeIconX2()
			if isMe and list:
				list.EnableItem(itemId, true)
				list.coolDown(itemId)
				whenFinishCountdown(itemId)
		ID.BOMB, ID.BOMB_5:
			if list:
				list.EnableItem(itemId, true)
				if isMe:
					list.coolDown(itemId)


## the cooldown ended: an item on auto use is used again (buff items only when no boss skill is on)
## TODO(GĐ2): GuiBuffItemList.onSpeedUpCountdownEnd
static func whenFinishCountdown(itemId: int) -> void:
	var room := RoomScene.instance
	if room == null or room.guiSkillItemList == null:
		return
	if itemId == ID.SUMMON_BOSS:
		return
	if itemId in BUFFS:
		if room.myGun and not room.myGun.haveBuff():
			checkAutoAndActiveItemBuff()
		return
	var skill: ButtonItemSkill = room.guiSkillItemList.getSkillById(itemId)
	if skill and skill.isAutoUse:
		skill.useItem(true)


static func checkAutoAndActiveItemBuff() -> void:
	var room := RoomScene.instance
	for id in BUFFS:
		var skill: ButtonItemSkill = room.guiSkillItemList.getSkillById(id)
		if skill and skill.isAutoUse:
			skill.useItem(true)
