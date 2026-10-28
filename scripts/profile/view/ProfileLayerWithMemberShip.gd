## ProfileLayerWithMemberShip — ported from src/game/profile/ProfileLayerWithMemberShip.js
## The profile popup of a player with an active membership card (ProfileLayer.showLayer picks it): the card's popup
## background (MemberShipUtils.getPopupProfile), card name image, tab bar in a frame (inactive tabs transparent, the
## active one shown, white texts), tap on the membership info: the membership popup.
## The JS subclasses ProfileLayerWithMemberShip_1.._8 (one layout per member id, Res.PROFILE_LAYER_N_CCS, their panel
## positions / sizes; 6 Than Long / 7 Con Bang add the animated card icon spine on _nodeSpine) are the match blocks on
## _cardId below.
class_name ProfileLayerWithMemberShip
extends ProfileLayer

var _cardId := 1
var _spine: EventSpine = null


static func create() -> ProfileLayerWithMemberShip:
	return ProfileLayerWithMemberShip.new()


## ProfileLayerWithMemberShip.create: the layout of the current member id (1 for unknown ids)
static func _layoutCardId() -> int:
	var cardId := _currentMemberId()
	return cardId if cardId >= 1 and cardId <= 8 else 1


static func _currentMemberId() -> int:
	return MemberShipData.getInstance().getCurrentMemberId()


## Res.PROFILE_LAYER_7_CCS (res.gd still lists it as missing until it is regenerated)
static func _profileLayer7() -> String:
	var path: String = (Res as Script).get_script_constant_map().get("PROFILE_LAYER_7_CCS", "")
	return path if path != "" else "res://scenes/content/profile/ProfileLayerWithMemberShip_7.tscn"


func _getCCSFile() -> String:
	_cardId = _layoutCardId()
	match _cardId:
		2: return Res.PROFILE_LAYER_2_CCS
		3: return Res.PROFILE_LAYER_3_CCS
		4: return Res.PROFILE_LAYER_4_CCS
		5: return Res.PROFILE_LAYER_5_CCS
		6: return Res.PROFILE_LAYER_6_CCS
		7: return _profileLayer7()
		8: return Res.PROFILE_LAYER_8_CCS  # ca ho
	return Res.PROFILE_LAYER_1_CCS


func _init() -> void:
	super()
	var info: Control = ui("_layoutMembershipInfo")
	info.mouse_filter = Control.MOUSE_FILTER_STOP
	info.gui_input.connect(func(e: InputEvent):  # initPressableWidgetWithoutScale
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed \
				and Rect2(Vector2.ZERO, info.size).has_point(e.position):
			_onLayoutMembershipInfoPressed())


func _localize() -> void:
	super()
	InventoryItemUI._setText(ui("_txtMember"), Localization.text("txt_member_ship"))
	var cardId := _currentMemberId()
	UIUtils.loadTexture(ui("_imgPopup"), MemberShipUtils.getPopupProfile(cardId))
	if hasUi("_imgTitle"):  # (not in these layouts)
		UIUtils.loadTexture(ui("_imgTitle"), "title_info_1.png")
	UIUtils.loadTexture(ui("_imgMember"), MemberShipUtils.getCardNameFile(cardId))
	for pair in [["_labelRanking", "_btnRanking"], ["_labelReborn", "_btnReborn"], ["_labelAchievement", "_btnAchievement"],
			["_labelPersonalRecord", "_btnPersonalRecord"]]:
		var btn: Control = ui(pair[1])
		InventoryItemUI._fitWidth(ui(pair[0]), btn.size.x * btn.scale.x - 10)
	# ProfileLayerWithMemberShip_4 / _5 / _6 / _7 / _8._localize
	var popup: Control = ui("_imgPopup")
	match _cardId:
		4:
			UIUtils.setCocosWidth(popup, 610)
			_setPanelPos(_rankingPanel, 0.50, 0.37)
			_setPanelPos(_rebornPanel, 0.50, 0.37)
			_setPanelY(_achievementPanel, 0.365)
			_setPanelY(_personalRecordPanel, 0.365)
			_setPanelContentSize(_rebornPanel, "_panel", Vector2(530, 628), "_imgBgr")
		5:
			UIUtils.setCocosWidth(popup, 610)
			_setPanelPos(_rankingPanel, 0.50, 0.36)
			_setPanelPos(_rebornPanel, 0.50, 0.37)
			_setPanelPos(_achievementPanel, 0.50, 0.36)
			_setPanelPos(_personalRecordPanel, 0.50, 0.36)
			_setPanelContentSize(_rebornPanel, "_panel", Vector2(530, 628), "_imgBgr")
		6:
			UIUtils.setCocosWidth(popup, 610)
			UIUtils.setCocosX(ui("_imgFrame"), popup.size.x * 0.50)
			_setPanelPos(_rankingPanel, 0.50, 0.37)
			_setPanelPos(_rebornPanel, 0.50, 0.37)
			_setPanelPos(_achievementPanel, 0.50, 0.37)
			_setPanelPos(_personalRecordPanel, 0.50, 0.36)
			_setPanelContentSize(_rebornPanel, "_panel", Vector2(530, 633), "_imgBgr")
			_initSpine("ThanLong")
		7:
			UIUtils.setCocosWidth(popup, 620)
			UIUtils.setCocosX(ui("_imgFrame"), popup.size.x * 0.50)
			_setPanelPos(_rankingPanel, 0.50, 0.38)
			_setPanelPos(_rebornPanel, 0.50, 0.38)
			_setPanelPos(_achievementPanel, 0.50, 0.38)
			_setPanelPos(_personalRecordPanel, 0.50, 0.37)
			_setPanelContentSize(_rebornPanel, "_panel", Vector2(530, 633), "_imgBgr")
			_initSpine("ConBang")
		8:
			# the StudioX layout and its texture are 595 x 1136 like _7: no forced width
			UIUtils.setCocosX(ui("_imgFrame"), popup.size.x * 0.50)
			_setPanelPos(_rankingPanel, 0.50, 0.38)
			_setPanelPos(_rebornPanel, 0.50, 0.38)
			_setPanelPos(_achievementPanel, 0.50, 0.38)
			_setPanelPos(_personalRecordPanel, 0.50, 0.37)
			_setPanelContentSize(_rebornPanel, "_panel", Vector2(530, 633), "_imgBgr")
	# (rebornPanel.adjustBtnReborn(dy) is empty in the JS)


## _initSpine(anim): the membership icon spine (Icon_TL_CB) on the layout's anchor node _nodeSpine (its designer-only
## child _fake is not exported), with the diamond plate under it and Than Long's sparkle
func _initSpine(anim: String) -> void:
	if not hasUi("_nodeSpine") or (_spine and is_instance_valid(_spine)):
		return
	var spine := EventSpine.attach(ui("_nodeSpine"), Res.spine_member_ship_icon_atlas, anim, true)
	var sp := spine.getSprite()
	if sp == null:
		spine.queue_free()
		return
	MemberShipUtils.setIconSpineBg(sp, true)
	_spine = spine
	sp.update_skeleton(0)
	var sk := sp.get_skeleton()
	MemberShipUtils.applyIconSpineEffect(sp, anim, sk.get_bounds() if sk else Rect2())


## ProfileLayerWithMemberShip_1 / _2 / _3._initChild
func _initChild() -> void:
	super()
	match _cardId:
		1:
			_setPanelY(_rankingPanel, 0.39)
			_setPanelPos(_rebornPanel, 0.50, 0.39)
			_setPanelY(_achievementPanel, 0.39)
			_setPanelY(_personalRecordPanel, 0.39)
		2:
			_setPanelY(_rankingPanel, 0.38)
			_setPanelPos(_rebornPanel, 0.50, 0.39)
			_setPanelPos(_achievementPanel, 0.515, 0.38)
			_setPanelPos(_personalRecordPanel, 0.51, 0.38)
			_setPanelContentSize(_rebornPanel, "_panel", Vector2(530, 645), "_imgBgr")
			_setPanelContentSize(_achievementPanel, "_panelMain", Vector2(530, 640))
		3:
			_setPanelY(_rankingPanel, 0.37)
			_setPanelPos(_rebornPanel, 0.50, 0.375)
			_setPanelY(_achievementPanel, 0.37)
			_setPanelPos(_personalRecordPanel, 0.5025, 0.37)
			_setPanelContentSize(_rebornPanel, "_panel", Vector2(530, 628), "_imgBgr")


## panel.y = _imgPopup.height * py (Cocos, y up)
func _setPanelY(panel: Control, py: float) -> void:
	panel.position.y = (ui("_imgPopup") as Control).size.y * (1 - py)


func _setPanelPos(panel: Control, px: float, py: float) -> void:
	panel.position.x = (ui("_imgPopup") as Control).size.x * px
	_setPanelY(panel, py)


## RebornPanel / AchievementPanel.setPanelContentSize: the panel node takes that size around its anchor point
## (Reborn: its background _imgBgr too, 9 / 10 px smaller)
static func _setPanelContentSize(panel: BaseNode, nodeName: String, sz: Vector2, bgrName: String = "") -> void:
	_setContentSize(panel.ui(nodeName), sz)
	if bgrName != "":
		_setContentSize(panel.ui(bgrName), Vector2(sz.x - 9, sz.y - 10))


## node.setContentSize(size) keeping the Cocos anchor point (pivot) where it is (equal left/right, top/bottom anchors)
static func _setContentSize(n: Control, sz: Vector2) -> void:
	if n == null:
		return
	var old := RebornPanel._size(n)
	var ap := Vector2(n.pivot_offset.x / old.x if old.x > 0 else 0.5, n.pivot_offset.y / old.y if old.y > 0 else 0.5)
	var anchorPos := Vector2(n.offset_left, n.offset_top) + n.pivot_offset
	n.offset_left = anchorPos.x - ap.x * sz.x
	n.offset_right = n.offset_left + sz.x
	n.offset_top = anchorPos.y - ap.y * sz.y
	n.offset_bottom = n.offset_top + sz.y
	n.pivot_offset = ap * sz


func _onLayoutMembershipInfoPressed() -> void:
	hide_popup()
	MemberShipModule.getInstance().showPopup()


func _onBtnFeatureClicked(index: int) -> void:
	if _index == index:
		return
	super(index)
	if not _btns.has(index) or _index != index:
		return
	_showActiveTab(index)


## the active tab's button is shown (opacity 255) and the frame's highlight slides under it
func _showActiveTab(index: int) -> void:
	var btn: Control = _btns[index]
	btn.self_modulate.a = 1.0
	var active: Control = ui("_imgBtnActive")
	var frame: Control = ui("_imgFrame")
	var target := Vector2(UIUtils.getCocosX(btn), frame.size.y * 0.5) - active.pivot_offset
	var t := active.create_tween()
	t.tween_property(active, "position", target, 0.05)


func _refreshButtonsKeepActive() -> void:
	super()
	if _index >= 0 and _btns.has(_index):
		(_btns[_index] as CanvasItem).self_modulate.a = 1.0


## tabs transparent (cascade opacity off: the red dots stay) with white texts; achievements greyed when locked
func _refreshButton() -> void:
	super()
	for idx in _btns:
		(_btns[idx] as CanvasItem).self_modulate.a = 0.0
		InventoryItemUI._setColor(_labels[idx], Color.WHITE)
	if not AchievementData.getInstance().isEnable():
		var btn := _btns[INDEX.ACHIEVEMENT] as BaseButton
		btn.disabled = true
		btn.self_modulate.a = 1.0
		InventoryItemUI._setColor(_labels[INDEX.ACHIEVEMENT], Color.WHITE)
		btn.modulate = Color.WHITE
		GameUtils.setGrayScaleEnabled(btn, true)
