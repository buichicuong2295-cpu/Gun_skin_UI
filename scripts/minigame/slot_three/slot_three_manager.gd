## SlotThreeManager — ported from src/game/mini-game/menu/slot-three/SlotThreeManager.js
## Opens the Oracle Sphere layer on the lobby, random "lose" results, reward boards, x2 exp item hooks.
## TODO(GĐ4): InviteFriendToBoardModule.subscribeOnAnswerAccept / joinRoom (called to a freemode room while playing)
class_name SlotThreeManager
extends RefCounted

const RT := SlotThreeData.RESULT_TYPE
## CONSTANTS.NODE_NAME.SLOT_THREE_LAYER
const LAYER_NAME := "SLOT_THREE_LAYER"
## LobbyScene.Z_ORDER.SLOT_3 is above everything of the lobby; global popups (z 100) must stay on top here
const Z_ORDER := 90

static var _instance: SlotThreeManager = null

var _scene: Node = null
## room info when the player accepted an invitation to a freemode room
var _freeModeRoomInfoBeingCall = null


static func getInstance() -> SlotThreeManager:
	if _instance == null:
		_instance = SlotThreeManager.new()
	return _instance


func getScene() -> Node:
	return _scene if is_instance_valid(_scene) else null


func setScene(scene: Node) -> void:
	_scene = scene


func getLayer() -> Node:
	return getScene()


func checkCanChangeBet() -> bool:
	var s := getScene()
	return s != null and not s._isRunning


func checkIsUnlockFeature() -> bool:
	var me := LobbyModule.getInstance().getMyUserInfo()
	return me.get("level", 0) >= 50 or me.get("levelReborn", 0) > 0


func checkIsSpinning() -> bool:
	var s := getScene()
	return s != null and s._isRunning


func checkIsAutoSpin() -> bool:
	var s := getScene()
	return s != null and s._autoSpin


func checkCanBetAndSpin() -> bool:
	var currentBet := SlotThreeData.getInstance().getCurrentGoldBet()
	var currentGold: float = LobbyModule.getInstance().getMyUserInfo().get("gold", 0)
	if currentGold <= 0:
		return false
	return currentBet <= currentGold


## genListIconFailed: 3 different icons
func genListIconFailed() -> Array:
	var num := SlotThreeData.getInstance().getListIconId().size()
	var a := randi_range(1, num)
	var b := randi_range(1, num)
	var c := randi_range(1, num)
	while a == b or b == c or a == c:
		a = randi_range(1, num)
		b = randi_range(1, num)
		c = randi_range(1, num)
	return [a, b, c]


func getPosSpawnCoin() -> Vector2:
	var s := getScene()
	return s.getPosCoin() if s else Vector2.ZERO


func getPosSpawnExp() -> Vector2:
	var s := getScene()
	return s.getPosCollectExp() if s else Vector2.ZERO


## showRewardBoard(id, prize, callbackExp): big board for icons 9..12, at the centre of the scene
func showRewardBoard(id: int, prize: float, callbackExp: Callable) -> void:
	var s := getScene()
	if not s:
		return
	var board := SlotThreeBoard.createById(id)
	if not board:
		return
	board.z_index = SlotThreeData.SCENE_LAYOUT.BOARD
	s.add_child(board)
	var win := GameUtils.getWinSize(s)
	board.position = GameUtils.toLocal(s, Vector2(win.x * 0.5, win.y * 0.5))
	board.setPrize(prize)
	board.setCallback(func():
		if is_instance_valid(s):
			s._onAnimShowRewardDone()
		if callbackExp.is_valid():
			callbackExp.call())
	board.show_board()
	Sound.playSoundEffect(SoundEffects.slot3_many_gold)
	if isJackpot(id):
		Sound.playSoundEffect(SoundEffects.slot3_mega_win)


func hasBoard(iconId: int) -> bool:
	return iconId in [9, 10, 11, 12]


func isJackpot(iconId: int) -> bool:
	return iconId == 12


## randomFailedIcon: a fake losing result (3 different icons, or a pair of low icons + another)
## NOTE: returns "type" like the JS (the network handler reads "resultType", which JS leaves undefined)
func randomFailedIcon() -> Dictionary:
	var iconID := 0
	var x1_ids := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]
	var x2_ids := [1, 2, 3, 4, 5, 6]
	var r := randf() * 100
	var ratio := SlotThreeData.FAILED_ICON_RATIO
	for i in ratio.size() - 1:
		if r > ratio[i] and r <= ratio[i + 1]:
			iconID = i
			break
	var listIcon: Array
	var type: int
	if iconID == 0:
		listIcon = genListIconFailed()
		type = RT.X1
	else:
		var icon1: int = x2_ids[randi_range(0, x2_ids.size() - 1)]
		var icon3: int = x1_ids[randi_range(0, x1_ids.size() - 1)]
		while icon3 == icon1:
			icon3 = x1_ids[randi_range(0, x1_ids.size() - 1)]
		listIcon = [icon1, icon1, icon3]
		type = RT.X2
	return {"listIcon": listIcon, "type": type}


## icons 1..3 (rose, heart, ring) are the small rewards
func checkIsNormalIconReward(iconId: int) -> bool:
	return iconId == 1 or iconId == 2 or iconId == 3


func setBtnRankingVisible(visible: bool, delay: float = 0.0) -> void:
	var s := getScene()
	if s:
		s.setBtnRankingVisible(visible, delay)


func useX2ExpItem(result: int, userId: int, expireTime: float) -> void:
	var s := getScene()
	if s:
		s.useX2ExpItem(result, userId, expireTime)


func deactivateX2ExpItem(userId: int) -> void:
	var s := getScene()
	if s:
		s.deactivateX2ExpItem(userId)


## onInvitationToFreemodeAnswerAccept(roomInfo, guiInvitation)
func onInvitationToFreemodeAnswerAccept(roomInfo, _guiInvitation = null) -> void:
	if roomInfo == null:
		return
	_freeModeRoomInfoBeingCall = roomInfo
	if checkCanChangeBet():
		checkBeingCallToFreemodeRoom(true)


func checkBeingCallToFreemodeRoom(willSendLeaveRequest: bool) -> bool:
	if _freeModeRoomInfoBeingCall != null:
		if willSendLeaveRequest:
			SlotThreeNetworkHandler.getInstance().sendSlotThreeLeaveRequest()
		# TODO(GĐ4): InviteFriendToBoardModule.joinRoom(_freeModeRoomInfoBeingCall)
		_freeModeRoomInfoBeingCall = null
		return true
	return false


func resetFreeModeRoomInfoBeingCall() -> void:
	_freeModeRoomInfoBeingCall = null


func goToSlot3() -> void:
	var id: int = MiniGameConstants.MINIGAME_ID.SLOT_THREE
	if not MiniGameManager.canJoinMinigame(id):
		MiniGameManager.getInstance().showPopupNotEnoughResource(id)
		return
	SlotThreeNetworkHandler.getInstance().sendSlotThreeEnterRequest()


## showFeature: OracleSphereScene on the lobby (SlotThreeLayer.getParent = LobbyScene.instance)
## TODO(GĐ6): ResourceDownloader group SLOT_3 (hot update)
func showFeature() -> void:
	var parent := ScreenMgr.getCurrScreen()
	if not is_instance_valid(parent) or not parent is LobbyLayer or parent.has_node(LAYER_NAME):
		return
	var popup := OracleSphereScene.new()
	popup.name = LAYER_NAME
	popup.z_index = Z_ORDER
	parent.add_child(popup)
	popup.show_popup()


## getResultType(ids): X3 / X2 / X1 by the number of distinct icons
func getResultType(ids: Array) -> int:
	var m := {}
	for id in ids:
		m[id] = 1
	match m.size():
		1:
			return RT.X3
		2:
			return RT.X2
	return RT.X1
