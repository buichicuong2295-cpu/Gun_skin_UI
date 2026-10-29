## NocIndexTabBar — ported from src/game/mini-game/menu/nocindex/view/NocIndexTabBar.js (layout Ccs.NocIndexTabBar)
## Bottom tabs: Thị trường / Tin tức (unread count) / Xếp hạng (my rank, or a red dot when a daily reward waits) /
## Gọi vốn (bouncing badge while a free candle can be claimed). Unselected tabs are faded (badges stay opaque).
class_name NocIndexTabBar
extends BaseNode

const BTN_OPACITY_SELECTED := 255
const BTN_OPACITY_UNSELECTED := 160
const BADGE_RANK_FRAME := "icons/icon_reddot.png"
const BADGE_REDDOT_FRAME := "common_reddot.png"
const BADGE_FUNDING_BOUNCE := 8.0
const BADGE_FUNDING_BOUNCE_TIME := 0.45

var _onTabChanged: Callable = Callable()
var _activeTab := 0
var _buttonsByTab := {}
var _badgeTween: Tween = null
var _badgeHomeOffsets = null  # [offset_top, offset_bottom] of the layout (anchored to the button's bottom)
var _lastRemainSec := -1


static func adoptFrom(placeholder: Control) -> NocIndexTabBar:
	var t := NocIndexTabBar.new()
	EventUiUtils.adopt(t, placeholder)
	t._initTabBar()
	return t


func fitWidth(width: float) -> void:
	var p: Control = ui("_panelContainer")
	if width <= 0 or absf(p.size.x - width) < 0.01:
		return
	NocIndexUi.setPanelSize(p, Vector2(width, p.size.y))


func getHeight() -> float:
	return (ui("_panelContainer") as Control).size.y


func _initTabBar() -> void:
	var T := NocIndexConstants.Tab
	_buttonsByTab = {T.MARKET: ui("_btnMarket"), T.NEWS: ui("_btnNews"), T.RANKING: ui("_btnRanking"), T.FUNDING: ui("_btnFunding")}
	(ui("_txtMarket") as Label).text = Localization.text("txt_noc_index_tab_market")
	(ui("_txtNews") as Label).text = Localization.text("txt_noc_index_tab_news")
	(ui("_txtRanking") as Label).text = Localization.text("txt_noc_index_tab_ranking")
	(ui("_txtFunding") as Label).text = Localization.text("txt_noc_index_tab_funding")
	for n in ["_badgeNews", "_badgeRank", "_badgeFunding"]:
		(ui(n) as Control).visible = false
	for n in ["_btnMission", "_btnClose"]:
		if hasUi(n):
			(ui(n) as Control).visible = false


func onTouchEndEvent(sender: Control) -> void:
	for tabId in _buttonsByTab:
		if sender == _buttonsByTab[tabId]:
			_onClick(tabId)


## the price update progress (market tab) and the ranking reset countdown, if the layout has them
func _process(_dt: float) -> void:
	if hasUi("_progress"):
		var remain := NocIndexData.getInstance().getNextTickMs()
		var period := float(NocIndexConstants.PriceTickMs)
		(ui("_progress") as Range).value = clampf((1 - remain / period) * 100 if period > 0 else 0.0, 0, 100)
	if hasUi("_txtRemainTime"):
		var resetTs := NocIndexData.getInstance().getRankingResetTs()
		var ms := maxf(0, resetTs - NocIndexUtils.nowMs()) if resetTs > 0 else 0.0
		var sec := ceili(ms / 1000)
		if sec != _lastRemainSec:
			_lastRemainSec = sec
			(ui("_txtRemainTime") as Label).text = TimeUtil.toHHMMSS(ms / 1000)


func setOnTabChanged(fn: Callable) -> void:
	_onTabChanged = fn


func getRankingHudNode() -> Control:
	return ui("_btnRanking")


func setActiveTab(tabId: int) -> void:
	_activeTab = tabId
	for k in _buttonsByTab:
		_setTabOpacity(_buttonsByTab[k], BTN_OPACITY_SELECTED if k == tabId else BTN_OPACITY_UNSELECTED)


## the button's own look fades, its icon / label too, badges stay opaque
func _setTabOpacity(btn: Control, opacity: int) -> void:
	btn.self_modulate.a = opacity / 255.0
	for c in btn.get_children():
		if c is CanvasItem and not _isBadge(c):
			(c as CanvasItem).modulate.a = opacity / 255.0


func _isBadge(node: Node) -> bool:
	for n in ["_badgeNews", "_badgeRank", "_badgeFunding", "_progressBg", "Image_39"]:
		if hasUi(n) and node == ui(n):
			return true
	return hasUi("_txtRemainTime") and node == ui("_txtRemainTime").get_parent()


func _onClick(tabId: int) -> void:
	if _activeTab == tabId:
		return
	setActiveTab(tabId)
	if _onTabChanged.is_valid():
		_onTabChanged.call(tabId)


func syncBadges() -> void:
	var data := NocIndexData.getInstance()
	var unread := data.countUnreadNews()
	(ui("_badgeNews") as Control).visible = unread > 0
	var txtNews: Label = ui("_txtBadgeNews")
	txtNews.text = str(unread)
	TextUtils.fitTextWidth(txtNews, 33)
	# ranking: a pending daily reward turns the rank badge into a plain red dot
	var pendingReward = data.getPendingDailyRankingReward() != null
	var rank := _findMyRank(data.getUsersRanking())
	var badge: Control = ui("_badgeRank")
	var txtRank: Label = ui("_txtBadgeRank")
	if pendingReward:
		badge.visible = true
		UIUtils.loadTexture(badge, BADGE_REDDOT_FRAME)
		txtRank.visible = false
	else:
		badge.visible = rank > 0
		UIUtils.loadTexture(badge, BADGE_RANK_FRAME)
		txtRank.visible = true
		txtRank.text = "#" + str(rank)
		TextUtils.fitTextWidth(txtRank, 33)
	_syncBadgeFunding(data.isFreeCandleReady())


func _syncBadgeFunding(v: bool) -> void:
	var badge: Control = ui("_badgeFunding")
	badge.visible = v
	if v:
		if _badgeTween:
			return
		# bounce on the offsets: the badge is anchored to the button's bottom, so position.y is only right once the
		# button is laid out (the first sync can come before: it bounced around a stale spot far above the tab)
		if _badgeHomeOffsets == null:
			_badgeHomeOffsets = [badge.offset_top, badge.offset_bottom]
		_setBadgeLift(0.0, badge)
		_badgeTween = badge.create_tween().set_loops()
		_badgeTween.tween_method(_setBadgeLift.bind(badge), 0.0, BADGE_FUNDING_BOUNCE, BADGE_FUNDING_BOUNCE_TIME) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_badgeTween.tween_method(_setBadgeLift.bind(badge), BADGE_FUNDING_BOUNCE, 0.0, BADGE_FUNDING_BOUNCE_TIME) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	elif _badgeTween:
		_badgeTween.kill()
		_badgeTween = null
		_setBadgeLift(0.0, badge)


## the badge lifted (px up) from its layout spot
func _setBadgeLift(lift: float, badge: Control) -> void:
	if _badgeHomeOffsets == null or not is_instance_valid(badge):
		return
	badge.offset_top = _badgeHomeOffsets[0] - lift
	badge.offset_bottom = _badgeHomeOffsets[1] - lift


## my index in the top list, else the rank the server sent for me
func _findMyRank(users: Array) -> int:
	for i in users.size():
		if users[i].getUserID() == UserData.currentUserId:
			return i + 1
	var s = NocIndexData.getInstance().getSelfRankingInfo()
	return s.rank if s else 0
