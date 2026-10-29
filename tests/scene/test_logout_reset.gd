## Logout / account switch (LoginManager.clearDataBeforeLogin, LoginNetworkManager.sendLoginRequest), offline: account
## A gets several events, offers, mails, blind boxes, red dots...; it logs out (the disconnect the game asked for) and
## account B logs in: the LOGIN request clears every module first, so none of A's events / icons / dots / data is left;
## the one event B gets is the only one listed. The guard at the end lists every singleton (static _inst / _instance):
## each must be cleared by clearDataBeforeLogin, by its onDisconnect, by its owner, or be known to hold no account data.
## Run: godot --headless --path . res://tests/runner.tscn -- res://tests/scene/test_logout_reset.gd
extends Node

const EID := EventConstant.EVENT_ID
## the events EventManager lists (getEvents) + the feature events with a RootEventData
const EVENT_IDS := [EID.EVENT_22, EID.EVENT_16, EID.EVENT_23, EID.EVENT_24, EID.EVENT_25, EID.EVENT_27, EID.EVENT_28,
	EID.EVENT_30, EID.EVENT_31, EID.EVENT_33, EID.EVENT_35, EID.EVENT_36, EID.EVENT_15, EID.PROPHECY]

## singletons cleared through another one (owner -> its clear)
const COVERED_BY := {
	"Event15Manager": "Event15Data.clearLogin", "Event16Data": "Event16Manager.resetOnLogin",
	"Event22Data": "Event22Module.clearOnLogin", "Event25Data": "Event25Manager.reset",
	"Event31Data": "Event31Module.clearOnLogin", "Event31NetworkHandler": "Event31Module (no data)",
	"DataFriendModule": "FriendModule.reset", "QuestModuleData": "QuestModule.onDisconnect",
	"GuildNetworkClient": "GuildManager.clearOnLogin", "GuildNetworkHandler": "GuildManager.clearOnLogin",
	"NocIndexData": "NocIndexManager.clearLogin", "SlotThreeData": "SLOT3 info on enter",
}
## singletons without account data kept across a login (config, server-wide, UI, the login itself, a session that is
## refreshed when entered)
const NO_ACCOUNT_DATA := {
	"BotFreemodeManager": "free mode room bots (RoomScene clears)", "BroadcastManager": "server-wide broadcasts",
	"BroadcastNetworkManager": "no data", "ChannelMissionModule": "no data (ChannelMissionData)",
	"CheatModule": "dev cheats", "EventManager": "menu refs only (data in each event)",
	"FishConfigManager": "config", "ItemsNetworkHandler": "no data", "JackpotInfo": "server-wide jackpot",
	"ResourceManager": "resources", "LevelInfo": "level config", "LevelInfoNetworkHandler": "no data",
	"LobbyModule": "myUserInfo / constants come with USER_INFO / CONSTANTS", "LoginData": "the login itself",
	"LoginManager": "the login itself", "LoginNetworkManager": "the login itself", "SocialLogin": "SDK sessions",
	"BCModule": "mini-game session", "BingoData": "mini-game session", "BingoManager": "mini-game session",
	"BingoNetworkHandler": "no data", "ExpMinigameDataModule": "mini-game session", "LatCaModule": "mini-game session",
	"MiniGameManager": "menu ref", "SlotThreeManager": "mini-game session", "SlotThreeNetworkHandler": "no data",
	"ProfileModule": "no data", "RebornData": "REBORN_INFO after every login",
	"RebornNetworkHandler": "no data", "RecommendUpdateNetworkHandler": "no data",
	"SuperModeConfirmPopup": "UI", "ShopModuleData": "shop info after every login (ShopModule.reset)",
	"GuiSystemToast": "UI", "NotificationLayer": "UI cards (a few seconds)",
	"SystemModule": "server time / game functions after every login", "UnlockFeatureNetworkHandler": "no data",
	"WheelManager": "layer ref", "Event16NetworkHandler": "onDisconnect", "Event22NetworkHandler": "no data",
	"IapPayment": "store purchases of the device, kept to be validated again (products reload after every login)",
}

var _fail := 0
var _net: _FakeClient = null


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _listedIds() -> Array:
	return EventManager.getInstance().getEvents().map(func(e): return e["id"])


## account A: the info of every event (on, 1 h left) + data of other modules
func _receiveAccountA(now: float) -> void:
	for id in EVENT_IDS:
		var data := EventManager.getInstance().getEventDataById(id)
		data.setEnabled(true)
		data.setEXP(now + 3600)
		data.setToken(99)
	Event25Data.getInstance().setEnabled(true)
	Event25Data.getInstance().setEXP(now + 3600)
	OfferData.getInstance()._offers[1] = RefCounted.new()
	MailData.getInstance()._listItems = [RefCounted.new()]
	MedalShopData.getInstance()._listItems = [RefCounted.new()]
	LuckyStarManager.getInstance()._luckyStarInfo = LuckyStarInfo.new()
	UnlockFeatureData.getInstance().setRedDotFeature(UnlockFeatureData.FEATURE_ID.HOPE_STAR, true)
	UnlockFeatureData.getInstance().saveCurrentLevel()
	MemberShipData.getInstance().setIsAvailable(true)
	GuildManager.getInstance().setIsAvailable(true)
	ItemVipCoupon.getInstance().setIsAvailable(true)
	VipData.getInstance()._canClaimDailyGifts = true
	DailyModuleData.getInstance()._todayIndex = 3
	BlindBoxManager.getInstance()._pendingOpen = true
	RankingCommonModule.getInstance()._eventT1InfoPending = true
	PopupManager._showedPopups.append("POPUP_A")


func run() -> int:
	var now := TimeUtil.now()
	var oldClient = Net._client
	_net = _FakeClient.new()
	Net._client = _net
	Net._isConnected = true
	Net.setIsLoggedIn(true)

	# ── account A ──
	_receiveAccountA(now)
	_check("A: every event listed %s" % str(_listedIds()), _listedIds().size() == 11)  # 15 / prophecy: not listed, 25: needs its milestones
	_check("A: the all-events icon", EventManager.getInstance().getIcons(EventMenu.Type.Event).size() == 1)
	var menuA := EventMenu.new()
	add_child(menuA)
	menuA.setType(EventMenu.Type.Event)
	menuA.loadEvents(EventManager.getInstance().getIcons(EventMenu.Type.Event), true)
	_check("A: lobby menu has the all-events icon", menuA.getItem(EID.EVENT_ALL) != null)
	menuA.queue_free()
	await get_tree().process_frame

	# ── logout (the disconnect the game asked for: no popup) ──
	Net._hasPopupDisconnected = false
	Net._on_disconnected()
	await get_tree().process_frame

	# ── account B logs in: the LOGIN request clears the last account first ──
	LoginData.getInstance().setUserID(222)
	Net._isConnected = true
	LoginNetworkManager.getInstance().sendLoginRequest()
	LoginNetworkManager.getInstance().removeTimeout(PacketId.LOGIN)
	_check("B: LOGIN sent", _net.find(PacketId.LOGIN) != null)

	_check("B: no event of A listed (%s)" % str(_listedIds()), _listedIds().is_empty())
	_check("B: no all-events icon", EventManager.getInstance().getIcons(EventMenu.Type.Event).is_empty())
	for id in EVENT_IDS:
		var data := EventManager.getInstance().getEventDataById(id)
		_check("B: event %d off, no token" % id, not data.isAvailable() and not data.isEnabled() and data.getToken() == 0)
	_check("B: Event25Data off", not Event25Data.getInstance().isEnabled())
	_check("B: offers cleared", OfferData.getInstance()._offers.is_empty())
	_check("B: mails cleared", MailData.getInstance().getListItems().is_empty())
	_check("B: medal shop cleared", MedalShopData.getInstance()._listItems.is_empty())
	_check("B: lucky star cleared", LuckyStarManager.getInstance().getLuckyStarInfo() == null)
	_check("B: unlock feature red dot / saved level cleared",
		not UnlockFeatureData.getInstance().checkRedDotFeature(UnlockFeatureData.FEATURE_ID.HOPE_STAR)
		and UnlockFeatureData.getInstance()._lastestLevel == null)
	_check("B: membership off", not MemberShipData.getInstance()._isAvailable)
	_check("B: guild off", not GuildManager.getInstance()._isAvailable)
	_check("B: vip coupon off", not ItemVipCoupon.getInstance().isAvailable())
	_check("B: vip daily gift cleared", not VipData.getInstance()._canClaimDailyGifts)
	_check("B: daily gift cleared", DailyModuleData.getInstance()._todayIndex == -1)
	_check("B: blind box cleared", not BlindBoxManager.getInstance()._pendingOpen)
	_check("B: ranking hub cleared", not RankingCommonModule.getInstance()._eventT1InfoPending)
	_check("B: showed popups cleared", PopupManager._showedPopups.is_empty())

	# ── B gets one event: only that one ──
	var d30 := Event30Manager.getInstance().getData()
	d30.setEnabled(true)
	d30.setEXP(now + 600)
	_check("B: only its event listed", _listedIds() == [EID.EVENT_30])
	var menuB := EventMenu.new()
	add_child(menuB)
	menuB.setType(EventMenu.Type.Event)
	menuB.loadEvents(EventManager.getInstance().getIcons(EventMenu.Type.Event), true)
	var allItem := menuB.getItem(EID.EVENT_ALL) as AllEventItem
	_check("B: all-events icon with its event only", allItem != null and allItem.getItem(EID.EVENT_30) != null
		and allItem.getItem(EID.EVENT_27) == null)
	menuB.queue_free()
	d30.clearLogin()

	_guardSingletons()

	Net._client = oldClient
	Net._isConnected = false
	Net.setIsLoggedIn(false)
	await get_tree().process_frame
	return _fail


## every singleton is accounted for (a new module with account data adds its clear to clearDataBeforeLogin)
func _guardSingletons() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/login/login_manager.gd")
	var body := src.substr(src.find("func clearDataBeforeLogin"))
	var re := RegEx.create_from_string("(?m)^static var _(inst|instance)\\b")
	var reName := RegEx.create_from_string("(?m)^class_name (\\w+)")
	var missing := []
	var count := 0
	for path in _gdFiles("res://scripts"):
		var text := FileAccess.get_file_as_string(path)
		if re.search(text) == null:
			continue
		var m := reName.search(text)
		if m == null:
			continue
		var cls := m.get_string(1)
		count += 1
		if body.contains(cls + ".") or text.contains("func onDisconnect") or COVERED_BY.has(cls) \
				or NO_ACCOUNT_DATA.has(cls):
			continue
		missing.append(cls)
	_check("every singleton (%d) cleared or known without account data %s" % [count, str(missing)],
		count > 100 and missing.is_empty())


func _gdFiles(dir: String) -> Array:
	var out := []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_gdFiles(dir.path_join(d)))
	return out


class _FakeClient extends GsnClient:
	var sent: Array = []  # OutPacket (putData done)

	func send(packet: OutPacket) -> void:
		sent.append(packet)

	func poll() -> void:
		pass

	func disconnectNow() -> void:
		pass

	func find(cmdId: int) -> OutPacket:
		for i in range(sent.size() - 1, -1, -1):
			if sent[i].getCmdId() == cmdId:
				return sent[i]
		return null
