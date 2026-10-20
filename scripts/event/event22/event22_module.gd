## Event22Module — ported from src/game/event/event22/Event22Module.js
## (fakeData / genExchangeGifts dev helpers live in tests/scene/test_event22.gd)
## TODO(GĐ3): out-of-token "buy" (ShopModule.cmdSendShopInfo(SHOP_GOLD) + SHOP_SHOW_SHOP), QuestModule.showQuestLayer.
class_name Event22Module
extends RefCounted

static var _instance: Event22Module = null

var _data: Event22Data = Event22Data.getInstance()
var _popup: Node = null
var _popupRanking: Node = null


static func getInstance() -> Event22Module:
	if _instance == null:
		_instance = Event22Module.new()
		InboxRewardLayer.addEventDelegateProvider(_instance.getPopup)
	return _instance


func clearOnLogin() -> void:
	_data.clearLogin()


func getPopup() -> Node: return _popup if is_instance_valid(_popup) else null
func setPopup(popup: Node) -> void: _popup = popup
func getRankingPopup() -> Node: return _popupRanking if is_instance_valid(_popupRanking) else null
func setRankingPopup(popup: Node) -> void: _popupRanking = popup


func refreshReddot() -> void:
	var icon = EventManager.getInstance().getEventIcon(EventConstant.EVENT_ID.EVENT_22)
	if icon:
		icon.setRedDotVisible(_data.hasReddot())
	EventManager.getInstance().refreshEvent(EventConstant.EVENT_ID.EVENT_ALL)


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


## the ranking popup lives in the event popup's _layoutRankingPopup (slides in)
func showRankingPopup() -> Node:
	var p = getPopup()
	var parent: Node = p._layoutRankingPopup if p else null
	if not parent:
		return null
	var popup = parent.get_node_or_null("Event22RankingPopup")
	if not popup:
		popup = Event22RankingPopup.new()
		popup.name = "Event22RankingPopup"
		parent.add_child(popup)
	return popup


func checkAndSendTurnRequest(modeId: int, turn: int) -> bool:
	var token := _data.getToken()
	var mode := _data.getMode(modeId)
	var cost := mode.getCost() if mode else _data.getCurrentCost()
	if token < cost:
		showPopupOutOfToken()
		return false
	Event22NetworkHandler.getInstance().sendEvent22TurnRequest(modeId, turn)
	return true


func showPopupOutOfToken() -> void:
	var popupName := "PopupEvent22OutOfToken"
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.has_node(popupName):
		return
	var popup := PopupConfirmWithEmo.new()
	popup.name = popupName
	parent.add_child(popup)
	popup.runActionAppear()
	popup.setBtnCloseVisible(true)
	popup.setEmo("event22_token.png")
	popup.setMessage(Localization.text("txt_notify_not_enough_token").replace("@token@", Localization.text("txt_event22_token")))
	popup.setBtnFontSize(28)
	popup.setStringYes(Localization.text("TXT_BUY_MORE"))
	popup.setStringNo(Localization.text("TXT_FIND_MORE"))
	popup.setYesFunc(func(): PopupManager.showPopupUnavailable())  # TODO(GĐ3): gold shop
	popup.setNoFunc(func():
		var p = getPopup()
		if p:
			p.hide_popup()
		# TODO(GĐ3): QuestModule.showQuestLayer()
	)


## LoaderJS / loadRes groups: assets ship with the build
func showPopup() -> Node:
	var parent := PopupManager.getParentForPopup()
	if parent == null:
		return null
	var popup = parent.get_node_or_null("Event22Popup")
	if not popup:
		popup = Event22Popup.new()
		popup.name = "Event22Popup"
		popup.modulate.a = 0
		parent.add_child(popup)
		popup.create_tween().tween_property(popup, "modulate:a", 1.0, 0.2)
	return popup


func showEffectBoom(callback: Callable) -> void:
	var p = getPopup()
	if not p:
		return
	var effect := Event22EffectBoom.new()
	effect.setExplosionCallback(callback)
	p.add_child(effect)
	EventUiUtils.setLocalZOrder(effect, 100)
	effect.play()
