## Main — boot scene (replaces main.js + the cc.game.onStart flow): registers module handlers on Net and the screens
## on ScreenMgr, then opens LOGIN.
## Screens so far: LOGIN (LoginScene), LOBBY (LobbyLayer, early subset), ROOM_* (RoomScene core).
extends Node

const ROOM_SCREENS := [ScreenMgr.SCREEN_ID.ROOM_NORMAL, ScreenMgr.SCREEN_ID.ROOM_VIP, ScreenMgr.SCREEN_ID.ROOM_VIP_ROYAL,
	ScreenMgr.SCREEN_ID.ROOM_AQUARIUM, ScreenMgr.SCREEN_ID.ROOM_DRAGON_PALACE]


static var _webPlaytestCreditPendingFor := 0


func _ready() -> void:
	if PrototypeQA.enabled():
		PrototypeQA.boot()
		return
	if OS.has_feature("web") and OS.is_debug_build() and GC.SERVER_ID == GC.SERVER_SANDBOX:
		EventBus.addListenerToNode(Net, CustomEvent.PROFILE_UPDATED, get_script()._ensureWebPlaytestBalance)
	# iPhone notch / home indicator: the game in the safe area, black bands (as the JS client)
	SafeArea.applyLetterbox()
	# fr.Localization.init -> setOptionLanguage: the saved language (and its text sheets) before the first screen
	Localization.setOptionLanguage()
	for h in [LoginNetworkManager.getInstance(), SystemModule.getInstance(), LobbyModule.getInstance(), RoomModule.getInstance(),
			MapSagaNetworkHandler.getInstance(), MemberShipModule.getInstance(), JackpotInfo.getInstance(),
			MailModule.getInstance(), QuestModule.getInstance(), InventoryNetworkHandler.getInstance(),
			MedalShopModule.getInstance(), DailyModule.getInstance(), AvatarModule.getInstance(), ProfileModule.getInstance(),
			AchievementNetworkHandler.getInstance(), RebornNetworkHandler.getInstance(),
			PersonalRecordNetworkHandler.getInstance(), FriendModule.getInstance(),
			InviteFriendToBoardModule.getInstance(), StreakManager.getInstance().getNetworkHandler(),
			VipNetworkHandler.getInstance(), LuckyStarNetworkHandler.getInstance(), WheelNetworkHandler.getInstance(),
			GiftVoucherManager.getInstance().getNetwork(), BlindBoxManager.getInstance().getNetwork(),
			RankingNewModule.getInstance().getNetwork(), SurveyManager.getInstance().getNetwork(),
			ShopModule.getInstance(), ReplaceItemsManager.getInstance().getNetwork(),
			GuildManager.getInstance().getNetwork()]:
		Net.addHandler(h)
	# mini-game session: broadcast, unlock feature levels, mini-games
	for h in [BroadcastNetworkManager.getInstance(), UnlockFeatureNetworkHandler.getInstance(),
			SlotThreeNetworkHandler.getInstance(), LevelInfoNetworkHandler.getInstance(), BCModule.getInstance(),
			LatCaModule.getInstance(), BingoNetworkHandler.getInstance(), NocIndexManager.getInstance().getNetwork(),
			EndlessBossManager.getInstance().getNetwork()]:
		Net.addHandler(h)
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.ENDLESS_BOSS, func(): return EndlessBossLayer.new())
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.BAUCUA, func(): return BCScene.new())
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LATCA, func(): return LatCaScene.new())
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.BINGO, func(): return BingoScene.new())
	# event session: active event list, events
	for h in [EventActiveListNetworkHandler.getInstance(), AccumulatePayModule.getInstance(),
			Event22NetworkHandler.getInstance(), Event30Manager.getInstance().getNetwork(),
			Event31NetworkHandler.getInstance(), Event28Manager.getInstance().getNetwork(),
			Event37Manager.getInstance().getNetwork(),
			Event24Manager.getInstance().getNetworkHandler(), Event25Manager.getInstance().getNetworkHandler(),
			Event27Manager.getInstance().getNetwork(), Event33Manager.getInstance().getNetwork(),
			Event35Manager.getInstance().getNetwork(), Event23Manager.getInstance().getNetworkHandler(),
			Event15Manager.getInstance().getNetwork(), ProphecyManager.getInstance().getNetwork(),
			Event36Manager.getInstance().getNetwork()]:
		Net.addHandler(h)
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.EVENT_27, func(): return Event27Layer.new())
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.EVENT_28, func(): return Event28Layer.new())
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.EVENT_37, func(): return Event37Layer.new())
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.WHEEL, func(): return PinballLayer.new())
	# room session: the tutorial state (TUTORIAL_INFO / TUTORIAL_INFO_NEW), the item attributes (ITEMS_ACTION_CONSTANT)
	Net.addHandler(TutorialData.getInstance())
	Net.addHandler(ItemsNetworkHandler.getInstance())
	Net.addHandler(Event16NetworkHandler.getInstance())  # the festival fruits event (room drops)
	Net.addHandler(OfferNetworkManager.getInstance())  # OFFER_INFO (offer icons in the lobby / room, bankrupt offers)
	Net.addHandler(InviteFriendModule.getInstance())  # H5_INVITATION_* (lobby community submenu, invite friends)
	Net.addHandler(RecommendUpdateNetworkHandler.getInstance())  # RECOMMEND_UPDATE (lobby first-enter popup)
	Net.addHandler(CheatModule.getInstance().getHandler())  # CHEAT_SUCCESSFUL (dev cheats, non-live)
	Net.addHandler(RankingCommonModule.getInstance().getNetwork())  # RANKING_INFO / RANKING_DETAIL_INFO (ranking hub)
	Net.addHandler(ChannelMissionModule.getInstance())  # MISSION_* (the quiz of the shop's channel payment guide)
	if get_parent() == get_tree().root:  # the real game (not under a test runner): the floating dev button
		CheatModule.getInstance().initAssistiveTouch(get_tree())
		if OS.is_debug_build() and GC.SERVER_ID == GC.SERVER_SANDBOX and OS.get_cmdline_user_args().has("--skin-boss-assist"):
			var assist: Node = load("res://scenes/event/skin_puzzle_demo/boss_assist.gd").new()
			assist.name = "SkinPuzzleBossAssist"
			get_tree().root.add_child.call_deferred(assist)
	LoginManager.getInstance()

	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOGIN, func(): return LoginScene.new())
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOBBY, func(): return LobbyLayer.new())
	# room session: every room type is a RoomScene with its variant (VIP gold / platinum / aquarium / dragon palace)
	for id in ROOM_SCREENS:
		ScreenMgr.registerScreen(id, func(): return RoomScene.createForScreen(id))
	Net.disconnected.connect(_onDisconnected)

	ResourceManager.enabled = true  # screens load their resources behind the LoaderScene (boot: the first load)
	# ScreenUpdateAssets: the CDN content update first (mobile ZPS builds), the engine restarts after a patch
	CdnUpdate.run(func(): ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOGIN))


## lost connection: Net shows the reconnect popup on the current screen (NetworkConnector.onDisconnected)
func _onDisconnected() -> void:
	SystemManager.hideProcessing()


## the app came back from the background: a disconnect now reconnects without the popup (NetworkConnector)
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED:
		Net.setTimeEventShow()


static func _ensureWebPlaytestBalance(_profile: Variant = null) -> void:
	var info := LobbyModule.getInstance().getMyUserInfo()
	var player_id := int(info.get("userId", 0))
	var trial_id := int(UserData.getNumberFromKey("ICA_WEB_PLAYTEST_USER_ID", 0))
	if player_id != trial_id or trial_id < 1000000000 or trial_id >= 2000000000:
		return
	if UserData.getBoolFromKey("ICA_WEB_PLAYTEST_STARTER_GRANTED", false, true):
		return
	var gold := float(info.get("gold", 0))
	if gold >= 1000000.0:
		UserData.setBoolFromKey("ICA_WEB_PLAYTEST_STARTER_GRANTED", true, true)
		return
	if _webPlaytestCreditPendingFor == player_id:
		return
	_webPlaytestCreditPendingFor = player_id
	CheatModule.getInstance().addCoin(1000000.0 - gold)
