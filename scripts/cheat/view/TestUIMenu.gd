## TestUIMenu — ported from src/game/cheat/views/TestUIMenu.js (layout Ccs.TestUiMenu)
## The "Test UI" side panel of the assistive touch (non-live): slides in from the left (kept on hide), buttons that
## show a UI without its server flow — share boards in a room (dragon 5 elements / dragon 6 levels / others / festival
## fish with a fruit), a temporary profile cheat, blind box opening, guild level up, the 11 broadcast cases, the
## interact popup per membership level; "close on run", "clear all".
## (loadBoardAssets: Cocos sprite sheets, nothing to load in Godot)
## Room-only tests need RoomScene.instance (owned by the room port); without a room they say so with a toast.
## Not ported: the anti-bomb fish test (FishManager / Jackpot fish nodes with shieldUp + emoTroll: room port), the
## prophecy result test (ProphecyPopups.ResultPopup is bound to the prophecy layer's layout, not standalone).
class_name TestUIMenu
extends PopupBehavior

const FT := RoomConstants.FishType
const IID := ItemConstants.ITEM_ID
const ANIM_TIME := 0.25

var _closeOnRun := false
var _fishBoard = null  # ShareBoard
var _dragon5BoardType := 0
var _boardIdx := -1
var _blindBoxIndex := -1
var _blindBoxItemIds: Array = []
var _timeoutToRun: SceneTreeTimer = null
var _guildLevelUpPopup: Node = null
var _broadcastCases: Array = []  # {label, data: BroadcastData}
var _broadcastCaseIdx := -1
var _interactMemberLevel := -1


static func create() -> TestUIMenu:
	return TestUIMenu.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.TestUiMenu)
	name = "TestUIMenu"


func _ready() -> void:
	super()
	_initUI()
	_initEventListeners()


func ovr_rootNode() -> Control:
	return ui("_layoutPopup")


## _addChild(child, alignCenter): into the left container (centred)
func _addChild(child: Control, alignCenter: bool = true) -> void:
	var container: Control = ui("_container")
	container.add_child(child)
	if alignCenter:
		child.position = container.size * 0.5 - child.size * 0.5


## no close on an outside tap (_closeOnTouch is empty in the JS), no black layer
func _initUI() -> void:
	(ui("_checkboxCloseOnRun") as Control).visible = _closeOnRun
	CheatMenuUtils.onTap(ui("_btnCloseOnRun"), _toggleCloseOnRun)
	CheatMenuUtils.onTap(ui("_btnClearAll"), _clearAll)
	CheatMenuUtils.onTap(ui("_layoutClose"), _close)
	onClick(ui("_btnDragon5Board"), _testDragon5Board)
	onClick(ui("_btnDragon6Board"), _testDragon6Board)
	onClick(ui("_btnOthersBoard"), _testOthersBoard)
	onClick(ui("_btnTemp"), _testTemp)
	onClick(ui("_btnBB"), _testBB)
	onClick(ui("_btnProphecyResult"), _testProphecyResult)
	onClick(ui("_btnGuildLevelUp"), _testGuildLevelUp)
	onClick(ui("_btnAntiBomb"), _testAntiBomb)
	onClick(ui("_btnPopupTienCa"), _testFishBoard)
	if hasUi("_btnBroadcast"):
		onClick(ui("_btnBroadcast"), _testBroadcast)
	if hasUi("_btnPopupInteract"):
		onClick(ui("_btnPopupInteract"), _testPopupInteract)


func _toggleCloseOnRun() -> void:
	_closeOnRun = not _closeOnRun
	(ui("_checkboxCloseOnRun") as Control).visible = _closeOnRun


func onClick(widget: Control, callback: Callable) -> void:
	CheatMenuUtils.onTap(widget, func():
		if _closeOnRun:
			_close()
		callback.call())


func playShowAnimation(callback: Callable) -> void:
	var p: Control = ui("_layoutPopup")
	p.visible = true
	p.position.x = -p.size.x
	var t := p.create_tween()
	t.tween_property(p, "position:x", 0.0, ANIM_TIME)
	t.tween_callback(callback)


func playHideAnimation(callback: Callable) -> void:
	var p: Control = ui("_layoutPopup")
	p.position.x = 0
	var t := p.create_tween()
	t.tween_property(p, "position:x", -p.size.x, ANIM_TIME)
	t.tween_callback(func(): p.visible = false)
	t.tween_callback(callback)


func _clearAll() -> void:
	for c in (ui("_container") as Control).get_children():
		c.queue_free()
	if _fishBoard != null and is_instance_valid(_fishBoard):
		_fishBoard.queue_free()
	_fishBoard = null


func _testTemp() -> void:
	var cheat := CheatModule.getInstance()
	cheat.sendCmd("level;1000")
	cheat.sendCmd("gold;100000000")
	cheat.sendCmd("ticket;100000000")
	cheat.sendCmd("add_medal;100000000")


func _room() -> RoomScene:
	var room := RoomScene.instance
	if room == null or not is_instance_valid(room) or room.myGun == null:
		GuiSystemToast.showSystemToast("Test UI: needs a room")
		return null
	return room


func _removeBoard() -> void:
	if _fishBoard != null and is_instance_valid(_fishBoard):
		_fishBoard.queue_free()
	_fishBoard = null


## _showTestBoard: the previous test board removed, the new one kept on screen (preventAutoHide when the room port
## has it)
func _showTestBoard(room: RoomScene, fishType: int, reward: float, boardType: int = -1):
	_removeBoard()
	_fishBoard = ShareBoardUtils.showShareBoard(room, room.myGun, fishType, reward, boardType)
	if _fishBoard and _fishBoard.has_method("preventAutoHide"):
		_fishBoard.call("preventAutoHide")
	return _fishBoard


func _testDragon5Board() -> void:
	var room := _room()
	if room == null:
		return
	if _dragon5BoardType == 0 or _dragon5BoardType == 26:
		_dragon5BoardType = 12
	else:
		_dragon5BoardType += 1
	var fishId: int = FT.EARTH_DRAGON  # one of the 5 element dragons
	_showTestBoard(room, fishId, 3e12, _dragon5BoardType)
	if _fishBoard:
		_fishBoard.setBonusPercent(300, fishId)


## dragon 6 levels: 1x with buff, 0x without
func _testDragon6Board() -> void:
	var room := _room()
	if room == null:
		return
	var boardIds := [1, 2, 3, 5, 6, 7, 11, 12, 13, 15, 16, 17]
	_boardIdx = 0 if _boardIdx < 0 or _boardIdx >= boardIds.size() - 1 else _boardIdx + 1
	var boardId: int = boardIds[_boardIdx]
	_showTestBoard(room, FT.DRAGON, 3e12, boardId % 10)
	if _fishBoard and boardId > 10:
		_fishBoard.setBonusPercent(300, FT.DRAGON)


## thunder god, golden carp, boss lion, golden turtle (2 boards), king dragon, thunder cat, octopus mermaid, frog,
## boss Sua (Megalot), jackpot turtle / lion
func _testOthersBoard() -> void:
	var room := _room()
	if room == null:
		return
	var tuples := [[FT.FISH_CATHANTAI], [FT.GOLDEN_CARP], [FT.LION], [FT.WHEEL_BOSS, RoomModule.BOARD_TYPE.TURTLE_NORMAL],
		[FT.WHEEL_BOSS, RoomModule.BOARD_TYPE.TURTLE_SPECIAL_1], [FT.KING_DRAGON], [FT.THUNDER_CAT], [FT.OCTOPUS_MERMAID],
		[FT.FISH_COC], [FT.MEGALOT], [FT.JACKPOT, JackpotInfo.SKIN.TURTLE], [FT.JACKPOT, JackpotInfo.SKIN.LION]]
	_boardIdx = 0 if _boardIdx < 0 or _boardIdx >= tuples.size() - 1 else _boardIdx + 1
	var config: Array = tuples[_boardIdx]
	_showTestBoard(room, config[0], 3e12, config[1] if config.size() > 1 else -1)


## FishManager.createNewFishByType + shieldUp + emoTroll: the room port's fish nodes
func _testAntiBomb() -> void:
	GuiSystemToast.showSystemToast("Anti bomb test: not ported (room fish)")


## the festival fish board with a fruit: the board listens to the fruit drop when it is mine -> dispatched after the
## show (the first Event16 fruit, else the peach)
func _testFishBoard() -> void:
	var room := _room()
	if room == null:
		return
	var board = ShareBoardUtils.showShareBoard(room, room.myGun, FT.FESTIVAL_FISH, 3000000)
	if board == null:
		return
	if board.has_method("preventAutoHide"):
		board.call("preventAutoHide")
	var fruitIds: Array = Event16Data.getInstance().getAllFruitIds()
	var fruitId: int = fruitIds[0] if fruitIds.size() > 0 else Event16Constants.FRUIT_IDS[4]  # PEACH
	EventBus.dispatchCustomEvent(CustomEvent.EVENT16_FRUIT_DROP, RewardItemData.createWithData(fruitId, 1))


## _createBroadcastCases: 11 broadcast cases — Slot3, Pegasus (the shortest message: shows the scroll speed), 3
## jackpots (by room) x 3 membership widgets (0 -> Widget1, Con Bang -> Widget2, Than Long -> Widget3)
func _createBroadcastCases() -> Array:
	var cases := []
	var slot3 := BroadcastData.new()
	slot3.initTypeSlot3("NguDanSlot3", 88888888)
	cases.append({label = "1. Slot3 (bang thuong)", data = slot3})
	var pegasus := BroadcastData.new()
	pegasus.initTypePegasus(FT.PEGASUS_DIVINE, RoomConstants.ROOM_TYPE.DRAGON_PALACE)
	cases.append({label = "2. Than Ma xuat hien (bang thuong)", data = pegasus})
	var jackpots := [{roomType = RoomConstants.ROOM_TYPE.DRAGON_PALACE, name = "Jackpot Rong"},
		{roomType = RoomConstants.ROOM_TYPE.VIP_GOLD, name = "Jackpot Lan"},
		{roomType = RoomConstants.ROOM_TYPE.VIP_PLATINUM, name = "Jackpot Rua"}]
	var MID := MemberShipConstants.MEMBER_ID
	var members := [{id = 0, name = "khong hoi vien (Widget1)"}, {id = MID.CON_BANG, name = "Con Bang (Widget2)"},
		{id = MID.THAN_LONG, name = "Than Long (Widget3)"}]
	for jackpot in jackpots:
		for member in members:
			var index := cases.size() + 1
			var data := BroadcastData.new()
			data.initTypeFish("NguDanSo%d" % index, FT.JACKPOT, 123456789012, jackpot.roomType, member.id)
			cases.append({label = "%d. %s - %s" % [index, jackpot.name, member.name], data = data})
	return cases


## _testBroadcast: one case per tap, through the server's path (a BroadcastResponse to onBroadcastResponse, no interval)
func _testBroadcast() -> void:
	if _broadcastCases.is_empty():
		_broadcastCases = _createBroadcastCases()
	_broadcastCaseIdx = 0 if _broadcastCaseIdx < 0 or _broadcastCaseIdx >= _broadcastCases.size() - 1 else _broadcastCaseIdx + 1
	var testCase: Dictionary = _broadcastCases[_broadcastCaseIdx]
	print("[TestUIMenu] Broadcast case ", testCase.label, " | ", testCase.data.getMessage())
	var response := BroadcastNetworkManager.BroadcastResponse.new(PackedByteArray())
	response.broadcasts = [testCase.data]
	response.interval = 0
	BroadcastNetworkManager.getInstance().onBroadcastResponse(response)


## _testPopupInteract: the interact popup with the membership level going 0 -> 8 (Ca Ho, by id), a fake user from my
## info in the room (only the name / level / gold / memberShipLevel changed)
func _testPopupInteract() -> void:
	var room := _room()
	if room == null:
		return
	var maxLevel: int = MemberShipConstants.MEMBER_ID.CA_HO
	_interactMemberLevel = 0 if _interactMemberLevel < 0 or _interactMemberLevel >= maxLevel else _interactMemberLevel + 1
	var userInfo := _createFakeUserInRoom(room, _interactMemberLevel)
	print("[TestUIMenu] InteractPopup member level ", _interactMemberLevel, " ", userInfo["userName"])
	RoomModule.getInstance().showGuiUseItem(userInfo)


func _createFakeUserInRoom(room: RoomScene, memberLevel: int) -> Dictionary:
	var fake: Dictionary = (room.myGun.userInfo as Dictionary).duplicate(true) if room.myGun and room.myGun.userInfo else {}
	fake["userName"] = "HoiVienCap%d" % memberLevel
	fake["level"] = 999
	fake["gold"] = 123456789
	fake["memberShipLevel"] = memberLevel
	return fake


func _testBB() -> void:
	if _blindBoxItemIds.is_empty():
		_blindBoxItemIds = [IID.YUGIOH_SECRET_GUN, IID.SAIYAN_GUN, IID.TANJIRO_SECRET_GUN]
	_blindBoxIndex += 1
	if _blindBoxIndex >= _blindBoxItemIds.size():
		_blindBoxIndex = 0
	var itemId: int = _blindBoxItemIds[_blindBoxIndex]
	print("Set timeout to show index ", _blindBoxIndex, " ", itemId)
	var timer := get_tree().create_timer(1.0)
	_timeoutToRun = timer
	timer.timeout.connect(func():
		if _timeoutToRun != timer:
			return
		BlindBoxManager.getInstance().showOpenBlindBoxPopup(IID.BLIND_BOX_GUN, [ItemGiftData.create(itemId, 60)]))


## ProphecyResultPopup is the prophecy layer's inner popup (bound to that layout): not standalone in the port
func _testProphecyResult() -> void:
	GuiSystemToast.showSystemToast("Prophecy result test: open it from the prophecy layer")


## the popup is window sized: on the popup parent (the JS adds it to the left container, Cocos popups ignore it)
func _testGuildLevelUp() -> void:
	if _guildLevelUpPopup != null and is_instance_valid(_guildLevelUpPopup):
		_guildLevelUpPopup.queue_free()
	_guildLevelUpPopup = GuildLevelUpPopup.showPopup()
