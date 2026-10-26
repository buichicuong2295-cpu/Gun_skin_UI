## Room item bar vs the server's counts, offline: a super mode where each use costs 2 items (SUPER_MODE_INFO itemNeed),
## enter with 5 x2 exp / 4 bombs, use them, quick buy x2, inventory lists (INVENTORY_LIST) landing in the room, a room
## change (ZONE_INFO rebuilds the bar from ItemsManager). After every step the bar and ItemsManager == the server.
## The sandbox showed the server takes itemNeed a use (5 -> 3) and gives the quick buy amount (factor x amount).
## Run: godot --headless --path . res://tests/runner.tscn -- res://tests/scene/test_room_item_sync.gd
extends Node

const ID := ItemConstants.ITEM_ID
const B := RoomConstants.BuffId
const SHOP_ID_X2EXP := 30007

var _fail := 0
var _srv := {ID.X2EXP: 5, ID.BOMB: 4}  # what the server holds


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _inventoryList() -> Dictionary:
	var items := []
	for id in _srv:
		items.append({"itemId": id, "quantity": _srv[id]})
	return {"simpleItems": items}


## the bar and the inventory hold what the server holds
func _expect(room: RoomScene, step: String) -> void:
	for id in _srv:
		var s: ButtonItemSkill = room.guiSkillItemList.getSkillById(id)
		var bar := s.getAmount() if s else 0.0
		var inv := ItemsManager.getInstance().getItemAmount(id)
		_check("%s: item %d bar %s inventory %s == server %s" % [step, id, bar, inv, _srv[id]], bar == _srv[id] and inv == _srv[id])


func run() -> int:
	var lobby := LobbyModule.getInstance()
	lobby.myUserInfo = {"userId": 1, "gold": 5e6, "avatar": "", "level": 30, "medal": 1000}
	lobby.cmdReceiveInventory(_inventoryList())
	lobby.onItemInfoResponseNew({"inventories": [{"itemId": ID.X2EXP, "skill": {"time": 30, "cooldown": 2}}]})
	var room := RoomScene.new()
	add_child(room)
	room.onZoneInfo(_zoneInfo())
	room.myGun.isMine = true
	var bar := room.guiSkillItemList
	_expect(room, "enter")
	# super mode 1 (x100) with my gun: 2 items a use for x2 exp and bombs
	var rm := RoomModule.getInstance()
	SystemModule.GAME_FUNCTION["FREEMODE_SUPERMODE"] = true
	rm.listSuperMode = [1, 100, 10000]
	room.myGun.initGunItemList([], [1, 100, 10000])
	rm.superModeConfig = {"items": [ID.X2EXP, ID.BOMB], "configs": [{"goldMin": 0, "modesUnlocked": 1,
		"gunUnlocked": rm.getGunPowerByClientID(room.myGun.gunId), "gunMin": 0, "itemNeed": 2}]}
	rm.superModeUseRate = {}
	room.ReceiveSuperModeChange(1, 100)
	room.mySuperModeChange()
	_check("x2 exp costs 2 a use", rm.getMyNumItemPerUse(ID.X2EXP) == 2 and rm.getMyNumItemPerUse(ID.BOMB) == 2)
	# two uses (the server takes 2 each): 5 -> 3 -> 1
	for k in 2:
		_useItem(ID.X2EXP)
		_srv[ID.X2EXP] -= 2
		_expect(room, "use %d" % (k + 1))
		_skill(B.X2EXP, false)
	# the user's case: a new table / room (ZONE_INFO) builds the bar from the inventory -> it must still say 1, not 3
	room.onZoneInfo(_zoneInfo())
	room.ReceiveSuperModeChange(1, 100)
	_expect(room, "room change")
	# a bomb (OPEN_BOMB success): the server takes 2
	var ob := RoomPackets.CmdReceiveIngameOpenBomb.new()
	ob.result = RoomPackets.USE_ITEM.SUCCESS
	ob.userId = 1
	ob.itemId = ID.BOMB
	rm.cmdReceiveIngameOpenBomb(ob)
	_srv[ID.BOMB] -= 2
	_expect(room, "bomb")
	# quick buy x2 (MEDAL_SHOP_BUY_ITEM amount 2): the icon flies to the bar
	var shopItem := MedalShopData.Item.new()
	shopItem._id = SHOP_ID_X2EXP
	shopItem._itemId = ID.X2EXP
	shopItem._price = 10
	shopItem._priceUnit = -4  # shells
	var msd := MedalShopData.getInstance()
	msd.setListItems([shopItem])
	msd.setShopIdItemIdMap({SHOP_ID_X2EXP: ID.X2EXP})
	MedalShopQuickBuyPopup.showPopup(room)
	await get_tree().create_timer(0.5).timeout
	_buy(2)
	_srv[ID.X2EXP] += 2
	await get_tree().create_timer(1.6).timeout
	_expect(room, "quick buy x2")
	# another x2 with an inventory list landing during the flight (a reward popup closed): counted once
	_buy(2)
	_srv[ID.X2EXP] += 2
	await get_tree().create_timer(0.3).timeout
	lobby.cmdReceiveInventory(_inventoryList())
	await get_tree().create_timer(1.3).timeout
	_expect(room, "quick buy x2 + inventory list in flight")
	# a use, then the server's list after a mail claim (+3): the bar takes the server's count
	_useItem(ID.X2EXP)
	_srv[ID.X2EXP] -= 2
	_expect(room, "use 3")
	_skill(B.X2EXP, false)
	_srv[ID.X2EXP] += 3
	lobby.cmdReceiveInventory(_inventoryList())
	await get_tree().process_frame
	_expect(room, "inventory list")
	# the bombs run out on the server (an other device): the list removes the button
	_srv[ID.BOMB] = 0
	lobby.cmdReceiveInventory(_inventoryList())
	await get_tree().process_frame
	_expect(room, "bombs gone")
	_check("bomb button removed", bar.getSkillById(ID.BOMB) == null)
	room.ReceiveSuperModeChange(1, 1)
	var qb := MedalShopQuickBuyPopup.getCurrent()
	if qb:
		qb.queue_free()
	room.queue_free()
	return _fail


func _buy(amount: int) -> void:
	var r := MedalShopModule.BuyMedalShopItemResponse.new()
	r.returnCode = MedalShopData.BUY_SUCCESS
	r.itemId = SHOP_ID_X2EXP
	r.amount = amount
	r.userMedal = 900
	MedalShopModule.getInstance().onBuyMedalShopItemResponse(r)


## the server accepts my item (INGAME_USE_ITEM success)
func _useItem(itemId: int) -> void:
	var r := RoomPackets.CmdReceiveIngameUseItem.new()
	r.result = RoomPackets.USE_ITEM.SUCCESS
	r.userId = 1
	r.itemId = itemId
	RoomModule.getInstance().cmdReceiveIngameUseItem(r)


func _skill(skillType: int, active: bool) -> void:
	var c := RoomPackets.CmdReceiveIngameSkill.new()
	c.skillType = skillType
	c.isActive = active
	c.userId = 1
	RoomModule.getInstance().onBuffResponse(c)


func _zoneInfo() -> RoomPackets.CmdReceiveIngameZoneInfoNew:
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 5e6, "gunPower": 1, "level": 30}]
	return z
