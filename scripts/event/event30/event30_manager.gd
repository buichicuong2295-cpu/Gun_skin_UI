## Event30Manager — ported from src/game/event/event30/Event30Manager.js
## (fakeData / fakeTurn dev helpers are in tests/scene/test_event30.gd)
## TODO(GĐ3): PopupRuleManager.popupPayForToken (shop/offer), QuestModule.showQuestLayer, Event30QuickPlayEffect
## (class is not defined anywhere in client_master either).
class_name Event30Manager
extends RootEventManager

const LOG_TAG := "[Event30Manager]"

static var _instance: Event30Manager = null

var _rankingPopup: Node = null


static func getInstance() -> Event30Manager:
	if _instance == null:
		_instance = Event30Manager.new()
	return _instance


func _init() -> void:
	_data = Event30Data.new()
	_network = Event30NetworkHandler.new()
	InboxRewardLayer.addEventDelegateProvider(getPopup)


func getData() -> Event30Data: return _data
func getNetwork() -> Event30NetworkHandler: return _network
func setRankingPopup(popup: Node) -> void: _rankingPopup = popup
func getRankingPopup() -> Node: return _rankingPopup if is_instance_valid(_rankingPopup) else null


func checkAndSendTurnRequest(modeId: int, turn: int) -> bool:
	var token := getData().getToken()
	var mode := getData().getMode(modeId)
	var cost := mode.getCost() if mode else getData().getCurrentCost()
	if token < cost:
		showPopupOutOfToken()
		return false
	getNetwork().sendTurnRequest(modeId, turn)
	return true


func showPopupOutOfToken() -> void:
	var popupName := "PopupEvent30OutOfToken"
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.has_node(popupName):
		return
	var popup := PopupConfirmWithEmo.new()
	popup.name = popupName
	parent.add_child(popup)
	popup.runActionAppear()
	popup.setBtnCloseVisible(true)
	popup.setEmo("event30_token.png")
	popup.setMessage(Localization.text("txt_notify_not_enough_token").replace("@token@", Localization.text("txt_event30_token")))
	popup.setBtnFontSize(28)
	popup.setStringYes(Localization.text("TXT_BUY_MORE"))
	popup.setStringNo(Localization.text("TXT_FIND_MORE"))
	popup.setYesFunc(func(): PopupManager.showPopupUnavailable())  # TODO(GĐ3): PopupRuleManager.popupPayForToken()
	popup.setNoFunc(func():
		var p = getPopup()
		if p:
			p.hide_popup()
		# TODO(GĐ3): QuestModule.showQuestLayer()
	)


func showPopupDontHaveAnyGifts() -> void:
	var p = getPopup()
	if not p or p.has_node("PopupDontHaveAnyGifts"):
		return
	var popup := PopupInformWithEmo.new()
	popup.name = "PopupDontHaveAnyGifts"
	p.add_child(popup)
	popup.setMessage(Localization.text("txt_event22_dont_have_any_gitfs"))
	popup.setEmo("emo_6.png")
	popup.runActionAppear()


## LoaderJS / resource group download: everything ships with the build
func showPopup() -> void:
	var popupName := "Event30Popup"
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.has_node(popupName):
		return
	var popup := Event30Popup.new()
	popup.name = popupName
	popup.modulate.a = 0
	parent.add_child(popup)
	popup.create_tween().tween_property(popup, "modulate:a", 1.0, 0.2)


func showRankingPopup() -> void:
	var parent := PopupManager.getParentForPopup()
	if parent == null:
		return
	_rankingPopup = Event30RankingPopup.new()
	_rankingPopup.z_index = 100
	parent.add_child(_rankingPopup)
	_rankingPopup.show_popup()


func refreshReddot() -> void:
	var icon = EventManager.getInstance().getEventIcon(EventConstant.EVENT_ID.EVENT_30)
	if icon:
		icon.setRedDotVisible(getData().hasReddot())
	EventManager.getInstance().refreshEvent(EventConstant.EVENT_ID.EVENT_ALL)
