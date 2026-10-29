## RankingCommonPopup — ported from src/game/ranking-common/view/RankingCommonPopup.js (layout Ccs.RankingCommonPopup)
## The ranking hub: a tab per available ranking type at the bottom (RankingCommonButtonTab, scaled to fit, the
## choose frame under the selected one, times refreshed every second), the selected type's view above: the royal
## table, or the feature's own ranking view embedded (free mode table, NocIndex ranking tab, guild league tab, event
## T1 ranking popup, endless boss ranking) with its black layer / close behaviour / show action turned off and its
## close button closing the hub. A type without a view opens its feature (openExternalRanking). Guild without a
## guild: the guild search popup. Tap outside the content (the navigation bar, the close buttons, the view's popup)
## closes it, as does the back key. HIDE_RANKING_COMMON_POPUP (guild joined / created) hides it.
## Embedding hints of a view (JS view._rankingCommon* fields) are metas rc_* set by RankingCommonModule.
## TODO(GĐ6): the blind box info popup of embedded views (showBlindBoxInfo, ItemsManager.showBlindPopupInfoPopup
## is not ported); the guild server connection (GuildNetworkClient.connectServer + maintain popup) before the guild
## search view: the unavailable popup only.
class_name RankingCommonPopup
extends PopupBehavior

const T := ProtoEnum.ranking.RankingType
const NOC_INDEX_REQUIRED_LEVEL := 220
const BLIND_BOX_INFO_Z_ORDER := 1000
const LAYOUT_ALPHA := 150
const CLOSE_MARGIN := 55.0
const TAB_PADDING_X := 8.0
const TAB_GAP := 4.0
const TAB_BASELINE := 0.33
const DEFAULT_PERCENT_Y := 0.55
## the converted layout has no 9-slice insets for these (csd LeftEage / RightEage / TopEage / BottomEage)
const NAVIGATION_MARGINS := [262, 36, 288, 36]
const CHOOSE_MARGINS := [49, 43, 54, 43]

var _tabs: Array = []
var _tabButtons: Array = []
var _currentType = null
var _currentView: Control = null
var _loadingType = null
var _chooseDefaultY := 0.0
var _tabTimer: Timer = null
var _hintDelegate: ItemHintDelegate = null
var _layoutPopup: Panel = null


static func create() -> RankingCommonPopup:
	return RankingCommonPopup.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.RankingCommonPopup)
	_initData()
	_initPopupShell()
	_tabTimer = Timer.new()
	_tabTimer.wait_time = 1.0
	_tabTimer.timeout.connect(_updateTabCountdown)
	add_child(_tabTimer)


func _initData() -> void:
	_tabs = []
	_tabButtons = []
	_currentType = null
	_currentView = null
	_loadingType = null


func _initPopupShell() -> void:
	_layoutPopup = ui("_layoutPopup") as Panel
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, LAYOUT_ALPHA / 255.0)
	_layoutPopup.add_theme_stylebox_override("panel", sb)
	_layoutPopup.mouse_filter = Control.MOUSE_FILTER_STOP
	_layoutPopup.gui_input.connect(_onLayoutPopupInput)
	_setPatchMargins(ui("_imgNavigation"), NAVIGATION_MARGINS)
	_setPatchMargins(ui("_imgChoose"), CHOOSE_MARGINS)
	var choose: Control = ui("_imgChoose")
	_chooseDefaultY = -choose.offset_bottom
	choose.visible = false
	var btn := TextureButton.new()
	btn.name = "_btnCloseCommon"
	UIUtils.loadButtonTextures(btn, "common_btn_close.png", "common_btn_close.png", "common_btn_close.png")
	var sz := btn.texture_normal.get_size() if btn.texture_normal else Vector2(76, 79)
	btn.size = sz
	btn.pivot_offset = sz * 0.5
	btn.z_index = 10
	add_child(btn)
	_btnClose = btn
	_btnClose.pressed.connect(_onBtnCloseClicked)
	_wireButton(btn)
	_resetCloseButtonPosition()


static func _setPatchMargins(n: Node, m: Array) -> void:
	if n is NinePatchRect:
		var np := n as NinePatchRect
		np.patch_margin_left = m[0]
		np.patch_margin_top = m[1]
		np.patch_margin_right = m[2]
		np.patch_margin_bottom = m[3]


func _resetCloseButtonPosition() -> void:
	var sz := _btnClose.size
	_btnClose.anchor_left = 1
	_btnClose.anchor_right = 1
	_btnClose.anchor_top = 0
	_btnClose.anchor_bottom = 0
	_btnClose.offset_left = -CLOSE_MARGIN - sz.x * 0.5
	_btnClose.offset_right = -CLOSE_MARGIN + sz.x * 0.5
	_btnClose.offset_top = CLOSE_MARGIN - sz.y * 0.5
	_btnClose.offset_bottom = CLOSE_MARGIN + sz.y * 0.5


func _enter_tree() -> void:
	RankingCommonModule.getInstance().setPopup(self)
	EventBus.addListenerToNode(self, RankingCommonConstants.Event.Info, func(_d = null): syncInfo())
	EventBus.addListenerToNode(self, RankingCommonConstants.Event.DetailInfo, func(_d = null): syncInfo())
	EventBus.addListenerToNode(self, RankingCommonConstants.Event.Reddot, func(_d = null): syncData())
	EventBus.addListenerToNode(self, CustomEvent.HIDE_RANKING_COMMON_POPUP, func(_d = null): hide_popup())


func _ready() -> void:
	super()
	_hintDelegate = ItemHintDelegate.new(self, BLIND_BOX_INFO_Z_ORDER)
	syncInfoAndRequestData()


func _exit_tree() -> void:
	_tabTimer.stop()
	if RankingCommonModule.getInstance()._popup == self:
		RankingCommonModule.getInstance().setPopup(null)


# ──────────────────────── tabs ────────────────────────

func _getTabContainer() -> Control:
	return ui("_layoutBtn") as Control


func _initTabs() -> void:
	var container := _getTabContainer()
	_removeTabButtons()
	_tabs = _normalizeDisplayTypes(_getAvailableDisplayTypes())
	_tabButtons = []
	for type in _tabs:
		var tab := RankingCommonButtonTab.create(type, _onTabClicked)
		tab.name = "_tab%d" % type
		container.add_child(tab)
		_tabButtons.append(tab)
	_layoutTabButtons()


func _removeTabButtons() -> void:
	for t in _tabButtons:
		if is_instance_valid(t):
			t.get_parent().remove_child(t)
			t.queue_free()
	_tabButtons = []


## the listed types whose feature is open (event T1 running, NocIndex / guild / endless boss unlocked, royal table
## not empty)
func _getAvailableDisplayTypes() -> Array:
	var module := RankingCommonModule.getInstance()
	var result := []
	for t in module.getDisplayTypes():
		var type = _normalizeDisplayType(t)
		if type == T.EventT1 and not module.isDisplayTypeAvailable(type):
			continue
		if type == T.NocIndex and not module.isNocIndexUnlocked():
			continue
		if type == T.Guild and not module.isGuildUnlocked():
			continue
		if RankingCommonConstants.isEndlessBossType(type) and not module.isEndlessBossUnlocked():
			continue
		if type == T.Royal and _hasEmptyRoyalRankingUsers():
			continue
		result.append(t)
	return result


func _hasEmptyRoyalRankingUsers() -> bool:
	var info = RankingCommonModule.getInstance().getRoyalCommonInfo()
	return info is Dictionary and (info.get("users", []) as Array).is_empty()


## the tabs centred in the bar, scaled down together when they do not fit
func _layoutTabButtons() -> void:
	var container := _getTabContainer()
	var count := _tabButtons.size()
	if container == null or count <= 0:
		_syncChooseFrame()
		return
	var containerWidth := container.size.x if container.size.x > 0 else get_viewport_rect().size.x
	var available := maxf(1.0, containerWidth - TAB_PADDING_X * 2)
	var baseWidth := _getMaxTabVisualWidth()
	var totalBase := baseWidth * count + TAB_GAP * (count - 1)
	var s := minf(1.0, available / totalBase)
	var scaledWidth := baseWidth * s
	var scaledGap := TAB_GAP * s
	var totalWidth := scaledWidth * count + scaledGap * (count - 1)
	var startX := maxf(TAB_PADDING_X, (containerWidth - totalWidth) * 0.5)
	for i in count:
		var tab: RankingCommonButtonTab = _tabButtons[i]
		tab.scale = Vector2.ONE * s
		tab.position = Vector2(startX + scaledWidth * (i + 0.5) + scaledGap * i, container.size.y * (1.0 - TAB_BASELINE))
	_syncChooseFrame()


func _getMaxTabVisualWidth() -> float:
	var w := 0.0
	for t in _tabButtons:
		w = maxf(w, t.getVisualWidth())
	return w if w > 0 else 90.0


func getTabButtons() -> Array:
	return _tabButtons


func getTabs() -> Array:
	return _tabs


func _onTabClicked(tab) -> void:
	if tab:
		selectType(tab.getType())


func selectType(type) -> void:
	if type == null:
		return
	type = _normalizeDisplayType(type)
	if _currentType == type and (is_instance_valid(_currentView) or _loadingType == type):
		_syncTabState()
		_syncEmbeddedCloseButton(_currentView)
		return
	_currentType = type
	_syncTabState()
	_showTypeView(type)


func getCurrentType():
	return _currentType


func getCurrentView() -> Control:
	return _currentView if is_instance_valid(_currentView) else null


func _syncTabState() -> void:
	for t in _tabButtons:
		t.setSelected(t.getType() == _currentType)
	_syncChooseFrame()


## the choose frame under the selected tab, as wide as the tab (scaled)
func _syncChooseFrame() -> void:
	var choose: Control = ui("_imgChoose")
	var tab := _getTabButtonByType(_currentType)
	if tab == null:
		choose.visible = false
		return
	var w: float = tab.getVisualWidth() * tab.scale.x
	var h := choose.size.y
	choose.visible = true
	choose.anchor_left = 0
	choose.anchor_right = 0
	choose.anchor_top = 1
	choose.anchor_bottom = 1
	choose.offset_left = tab.position.x - w * 0.5
	choose.offset_right = tab.position.x + w * 0.5
	choose.offset_top = -_chooseDefaultY - h
	choose.offset_bottom = -_chooseDefaultY
	choose.pivot_offset = Vector2(w * 0.5, h)


func _getTabButtonByType(type) -> RankingCommonButtonTab:
	for t in _tabButtons:
		if is_instance_valid(t) and t.getType() == type:
			return t
	return null


# ──────────────────────── views ────────────────────────

func _showTypeView(type) -> void:
	if _shouldOpenGuildFeature(type):
		_showGuildFeatureView(type)
		return
	_removeCurrentView()
	var module := RankingCommonModule.getInstance()
	if module.shouldLoadBeforeCreate(type):
		_loadAndRetryTypeView(type)
		return
	_currentView = module.createRankingView(type)
	if _currentView == null:
		_loadAndRetryTypeView(type)
		return
	_mountCurrentView(type)


func _removeCurrentView() -> void:
	if is_instance_valid(_currentView):
		_currentView.get_parent().remove_child(_currentView)
		_currentView.queue_free()
	_currentView = null
	_syncEmbeddedCloseButton(null)


## guild tab without a guild: the guild search popup embedded
func _shouldOpenGuildFeature(type) -> bool:
	if type != T.Guild:
		return false
	var manager := RankingCommonModule.findInstance("GuildManager")
	if manager == null:
		return false
	if manager.has_method(&"hasGuild"):
		return not manager.hasGuild()
	return RankingCommonModule.callIf(manager, &"getMyGuildInfo") == null


func _showGuildFeatureView(type) -> void:
	_loadingType = null
	_removeCurrentView()
	var manager := RankingCommonModule.findInstance("GuildManager")
	if RankingCommonModule.hasFn(manager, &"isAvailable") and not manager.isAvailable():
		PopupManager.inform(Localization.text("txt_feature_is_in_maintaining"), Emoticon.random(Emoticon.GROUP_NEGATIVE))  # maintain
		return
	if RankingCommonModule.findClass("GuildSearchPopup") == null:
		return
	if RankingCommonModule.getInstance().loadRankingViewResources(type, Callable()):
		if _currentType == type:
			_mountGuildFeatureView()


func _mountGuildFeatureView() -> void:
	var cls := RankingCommonModule.findClass("GuildSearchPopup")
	if cls == null:
		return
	var view = cls.new()
	if not view is Control:
		return
	_currentView = view
	view.set_meta(&"rc_scale", 0.9)
	view.set_meta(&"rc_offset_parent_height_y", 0.05)
	view.set_meta(&"rc_hide_black_layer", true)
	view.set_meta(&"rc_ignore_show_action", true)
	_prepareEmbeddedView(view)
	_layoutPopup.add_child(view)
	_syncEmbeddedCloseButton(view)
	_scaleEmbeddedView(view)
	_offsetEmbeddedViewPosition(view)
	if view.has_method(&"show_popup"):
		view.show_popup()
	_afterShowEmbedded(view)


func _loadAndRetryTypeView(type) -> void:
	if _loadingType == type:
		return
	_loadingType = type
	var module := RankingCommonModule.getInstance()
	var loaded := module.loadRankingViewResources(type, func():
		if not is_instance_valid(self):
			return
		if _loadingType == type:
			_loadingType = null
		if _currentType != type:
			return
		_currentView = module.createRankingView(type)
		if _currentView == null:
			_openExternalRanking(type)
			return
		_mountCurrentView(type))
	if not loaded:
		if _loadingType == type:
			_loadingType = null
		_openExternalRanking(type)


func _mountCurrentView(type) -> void:
	var view := _currentView
	if type == T.Guild and view.has_method(&"setGuildMilestoneTouchEnabled"):
		view.setGuildMilestoneTouchEnabled(false)
	if type == T.NocIndex and view.has_method(&"setRankingCommonEntryEnabled"):
		view.setRankingCommonEntryEnabled(true)
	_prepareEmbeddedView(view)
	_layoutPopup.add_child(view)
	_syncEmbeddedCloseButton(view)
	_fitEmbeddedView(view)
	_scaleEmbeddedView(view)
	_placeView(view)
	_offsetEmbeddedViewPosition(view)
	if view.has_method(&"markRankingDataPending"):
		view.markRankingDataPending()
	if view.has_method(&"show_popup"):
		view.show_popup()
	_afterShowEmbedded(view)
	_syncEmbeddedCloseButton(view)
	RankingCommonModule.getInstance().requestRankingByType(type)
	syncData()


## the view's node by its JS field name: a property of the script (PopupBehavior._btnClose / _bgr) or a layout node
static func _viewNode(view: Object, nodeName: String) -> Node:
	if not is_instance_valid(view):
		return null
	if nodeName in view:
		var v = view.get(nodeName)
		if v is Node and is_instance_valid(v):
			return v
	if view is BaseNode and (view as BaseNode).hasUi(nodeName):
		var n = (view as BaseNode)._nodes.get(nodeName)
		return n if is_instance_valid(n) else null
	return null


func _prepareEmbeddedView(view: Control) -> void:
	var back := _viewNode(view, "_btnBack")
	if back is CanvasItem:
		(back as CanvasItem).visible = false
	if view.get_meta(&"rc_ignore_show_action", false) and "_ignoreAction" in view:
		view.set("_ignoreAction", true)
	_disableEmbeddedCloseBehavior(view)
	_hideEmbeddedBlackLayer(view)


## the view no longer closes itself: no back key, no black layer / close layout taps, its close button rebound
func _disableEmbeddedCloseBehavior(view: Control) -> void:
	if view.get_meta(&"rc_close_disabled", false):
		return
	view.set_meta(&"rc_close_disabled", true)
	if view.has_method(&"removeEventListeners"):
		view.removeEventListeners()
	view.set_process_unhandled_input(false)
	for nodeName in ["_btnClose", "_layoutClose", "_layoutBack", "_layoutBlack"]:
		var n := _viewNode(view, nodeName)
		if n == null:
			continue
		for sig in [&"pressed", &"gui_input"]:
			if not n.has_signal(sig):
				continue
			for c in n.get_signal_connection_list(sig):
				var cb: Callable = c["callable"]
				if cb.get_object() == view:
					n.disconnect(sig, cb)
		if nodeName == "_layoutBlack" and n is Control:
			(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE


## after show (PopupBehavior._onShowDone turns the listeners back on)
func _afterShowEmbedded(view: Control) -> void:
	if is_instance_valid(view) and view.has_method(&"removeEventListeners"):
		view.removeEventListeners()


func _syncEmbeddedCloseButton(view) -> void:
	var embedded := _viewNode(view, "_btnClose") as BaseButton if view != null else null
	var usePopupClose := RankingCommonConstants.isEndlessBossType(_currentType) or embedded == null
	_btnClose.visible = usePopupClose
	_syncCloseButtonPosition(view)
	if embedded == null:
		return
	if usePopupClose:
		embedded.visible = false
		return
	embedded.visible = true
	if not embedded.get_meta(&"rc_close_bound", false):
		embedded.set_meta(&"rc_close_bound", true)
		embedded.pressed.connect(_onBtnCloseClicked)


## the hub's close button on the view's own one (_btnClose, else _btnBack), else the top right corner
func _syncCloseButtonPosition(view) -> void:
	var child: Control = null
	if view != null:
		child = _viewNode(view, "_btnClose") as Control
		if child == null:
			child = _viewNode(view, "_btnBack") as Control
	if child and child.is_inside_tree() and is_instance_valid(view) and view.get_parent():
		var centre: Vector2 = child.get_global_transform() * (child.size * 0.5)
		_btnClose.global_position = centre - _btnClose.size * 0.5
		return
	_resetCloseButtonPosition()


func _hideEmbeddedBlackLayer(view: Control) -> void:
	if not view.get_meta(&"rc_hide_black_layer", false):
		return
	for nodeName in ["_bgr", "_bg", "_background"]:
		var n := _viewNode(view, nodeName)
		if n is CanvasItem:
			var ci := n as CanvasItem
			ci.visible = false
			ci.modulate.a = 0.0
			if ci is Control:
				(ci as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE


## view.fit(size): the NocIndex tab fills from the top down to above the tab bar
func _fitEmbeddedView(view: Control) -> void:
	if not view.has_meta(&"rc_fit_size") or not view.has_method(&"fit"):
		return
	var fitSize: Vector2 = view.get_meta(&"rc_fit_size")
	if view.has_meta(&"rc_fit_bottom_spacing"):
		var percentY: float = view.get_meta(&"rc_percent_y", DEFAULT_PERCENT_Y)
		var topY := _layoutPopup.size.y * percentY
		var bottomY := _getLayoutButtonTopInPopup() + float(view.get_meta(&"rc_fit_bottom_spacing"))
		fitSize.y = maxf(200.0, topY - bottomY - float(view.get_meta(&"rc_fit_extra_height", 0.0)))
	view.fit(fitSize)


func _scaleEmbeddedView(view: Control) -> void:
	if not view.has_meta(&"rc_scale"):
		return
	# a Cocos layer scales around its centre; a zero-size node around its origin
	if view.size != Vector2.ZERO:
		view.pivot_offset = view.size * 0.5
	view.scale = Vector2.ONE * float(view.get_meta(&"rc_scale"))


## y += popup height * k (Cocos y up)
func _offsetEmbeddedViewPosition(view: Control) -> void:
	if not view.has_meta(&"rc_offset_parent_height_y"):
		return
	var dy := _layoutPopup.size.y * float(view.get_meta(&"rc_offset_parent_height_y"))
	if view.anchor_top != view.anchor_bottom or view.anchor_left != view.anchor_right:
		view.offset_top -= dy
		view.offset_bottom -= dy
	else:
		view.position.y -= dy


## the top of the tab bar, Cocos y in the popup layout
func _getLayoutButtonTopInPopup() -> float:
	var bar := _getTabContainer()
	return (_layoutPopup.position.y + _layoutPopup.size.y) - bar.position.y


func _placeView(view: Control) -> void:
	if view.get_meta(&"rc_use_center", false):
		var percentY: float = view.get_meta(&"rc_percent_y", DEFAULT_PERCENT_Y)
		var p := UIUtils.cocosToLocal(_layoutPopup, Vector2(_layoutPopup.size.x * 0.5, _layoutPopup.size.y * percentY))
		view.position = p - view.pivot_offset if view.size != Vector2.ZERO else p
		return
	if view.anchor_top != view.anchor_bottom or view.anchor_left != view.anchor_right:
		view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	else:
		view.position = Vector2.ZERO


func _openExternalRanking(type) -> void:
	RankingCommonModule.getInstance().openExternalRanking(type)


# ──────────────────────── data ────────────────────────

func syncData() -> void:
	_syncTabData()
	if not is_instance_valid(_currentView):
		return
	if _currentType != T.Royal:
		# the JS NocIndex view: syncData = onTabSelected
		if _currentType == T.NocIndex and _currentView.has_method(&"onTabSelected"):
			_currentView.onTabSelected()
		elif _currentView.has_method(&"syncData"):
			_currentView.syncData()
		return
	if _currentView.has_method(&"setData"):
		_currentView.setData(RankingCommonModule.getInstance().getRoyalCommonInfo())


func _syncTabData() -> void:
	for t in _tabButtons:
		if is_instance_valid(t):
			t.syncData()


func _requestAllRankingData() -> void:
	RankingCommonModule.getInstance().requestAllDisplayRankingInfo()


func _startTabCountdown() -> void:
	_updateTabCountdown()
	if _tabTimer.is_inside_tree():
		_tabTimer.start()


func _updateTabCountdown() -> void:
	_syncTabData()


## RANKING_INFO / DETAIL_INFO: the tabs again, the shown type kept when still listed
func syncInfo() -> void:
	var previous = _currentType
	_initTabs()
	var module := RankingCommonModule.getInstance()
	var want = previous
	if want == null:
		want = module.getAvailablePriorityType()
	if want == null:
		want = module.getPriorityType()
	var valid = _getValidType(want)
	if valid == null:
		if previous != null:
			return
		_clearCurrentView()
	else:
		selectType(valid)
	syncData()
	_startTabCountdown()


func syncInfoAndRequestData() -> void:
	syncInfo()
	_requestAllRankingData()


func _clearCurrentView() -> void:
	_currentType = null
	_loadingType = null
	_removeCurrentView()
	for t in _tabButtons:
		if is_instance_valid(t):
			t.setSelected(false)
	ui("_imgChoose").visible = false
	_syncEmbeddedCloseButton(null)


func _getValidType(type):
	type = _normalizeDisplayType(type)
	if _tabs.has(type):
		return type
	return _tabs[0] if not _tabs.is_empty() else null


## one endless boss tab (power) for both endless boss rankings, no duplicates
func _normalizeDisplayTypes(types: Array) -> Array:
	var result := []
	var hasEndlessBoss := false
	for t in types:
		var type = _normalizeDisplayType(t)
		if RankingCommonConstants.isEndlessBossType(type):
			if hasEndlessBoss:
				continue
			hasEndlessBoss = true
		if not result.has(type):
			result.append(type)
	return result


func _normalizeDisplayType(type):
	return T.EndlessBossPower if type == T.EndlessBossMemberShip else type


# ──────────────────────── touch / hints ────────────────────────

## a tap on the dim layer outside the content closes the hub
func _onLayoutPopupInput(e: InputEvent) -> void:
	if not _closeEnabled or not visible:
		return
	var released: bool = (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed) \
		or (GameUtils.isRealTouch(e) and not e.pressed)
	if not released:
		return
	var gp: Vector2 = _layoutPopup.get_global_transform() * e.position
	if not isTouchOnContent(gp):
		_onBtnCloseClicked()


## the bar, the close buttons, the view's popup frame (NocIndex: its top, list and my row) under a canvas point
func isTouchOnContent(globalPoint: Vector2) -> bool:
	var nodes: Array = [_getTabContainer(), _btnClose]
	var view := getCurrentView()
	if view:
		nodes.append(_viewNode(view, "_btnClose"))
		nodes.append(_viewNode(view, "_btnBack"))
		if _viewNode(view, "_panelContainer"):
			nodes.append(_viewNode(view, "_panelTop"))
			nodes.append(_viewNode(view, "_layoutList"))
			nodes.append(_viewNode(view, "_nodeMine"))
		else:
			var img := _viewNode(view, "_imgPopup")
			nodes.append(img if img else view)
	for n in nodes:
		if not n is Control or not is_instance_valid(n) or not (n as Control).is_visible_in_tree():
			continue
		var c := n as Control
		var local: Vector2 = c.get_global_transform().affine_inverse() * globalPoint
		if Rect2(Vector2.ZERO, c.size).has_point(local):
			return true
	return false


## a reward's hint (the royal rows): over the hub, pointing at the node
func showItemHintAtNode(itemId: int, node: CanvasItem, offsetY: float = 0) -> void:
	if _hintDelegate:
		_hintDelegate.showItemHintAtNode(itemId, 5, node, offsetY)


func hideItemHint() -> void:
	if _hintDelegate:
		_hintDelegate.hideItemHint()
