## ProfileLayer — ported from src/game/profile/ProfileLayer.js (layout Res.PROFILE_LAYER_CCS)
## Profile popup: my avatar (tap or the change button -> LIST_AVATAR -> AvatarPopup), 4 tabs: personal profile
## (RankingPanel: medals), achievements, reborn, personal records; active tab = disabled button + dark text.
## ProfileLayer.showLayer(index) / ProfileLayer.hideLayer() like the JS show / hide statics.
## With an active membership card the popup is a ProfileLayerWithMemberShip (the card's frame / layout).
class_name ProfileLayer
extends PopupBehavior

enum INDEX { RANKING = 0, ACHIEVEMENT = 1, REBORN = 2, PERSONAL_RECORD = 3 }

const COLOR_OFF := Color8(154, 208, 240)
const COLOR_ON := Color8(17, 86, 94)

var _index := -1
var _btns := {}
var _labels := {}
var _panels := {}
var _loads := {}
var _avatar: Avatar = null
var _rankingPanel: RankingPanel = null
var _achievementPanel: AchievementPanel = null
var _rebornPanel: RebornPanel = null
var _personalRecordPanel: PersonalRecordPanel = null


static func showLayer(index: int = INDEX.RANKING) -> ProfileLayer:
	var parent := PopupManager.getParentForPopup()
	if parent == null:
		return null
	var layer := parent.get_node_or_null("ProfileLayer") as ProfileLayer
	if layer:
		layer.show_popup()
	else:
		layer = ProfileLayerWithMemberShip.create() if MemberShipData.getInstance().isHavingCard() else ProfileLayer.new()
		PopupManager.showLayer(layer, "ProfileLayer", parent)
	layer._onBtnFeatureClicked(index)
	ProfileModule.getInstance().sendProfileRequest()
	PersonalRecordNetworkHandler.getInstance().sendPersonalRecordInfoRequest()
	return layer


static func hideLayer() -> void:
	var parent := PopupManager.getParentForPopup()
	var p := parent.get_node_or_null("ProfileLayer") if parent else null
	if p:
		p.queue_free()


func _init() -> void:
	super()
	syncAllChild(_getCCSFile())
	_initPopup()
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	_initAvatar()
	_initChild()
	_localize()


func _getCCSFile() -> String:
	return Res.PROFILE_LAYER_CCS


func _ready() -> void:
	super()
	EventBus.addListenerToNode(self, CustomEvent.PROFILE_ACHIEVEMENT_RESPONSE, _onProfileResponse)
	EventBus.addListenerToNode(self, AvatarModule.EVENT_MY_AVATAR_CHANGED, func(url): _avatar.updateAvatar(url))
	EventBus.addListenerToNode(self, CustomEvent.ACHIEVEMENT_UPDATE_INFO, func(_v): _refreshAchievementReddot())
	EventBus.addListenerToNode(self, CustomEvent.REBORN_UPDATE_INFO, func(_v): _onRebornUpdate())
	EventBus.addListenerToNode(self, PersonalRecordNetworkHandler.EVENT_INFO_UPDATED, func(_v): _onPersonalRecordUpdate())
	_refreshAchievementReddot()
	_refreshRebornReddot()
	_refreshPersonalRecordReddot()


## red dot on the achievement tab (common_reddot.png at 93 % / 95 %)
func _refreshAchievementReddot() -> void:
	_reddot(INDEX.ACHIEVEMENT, "reddot_achievement", 0.93).visible = AchievementData.getInstance().hasRedDot()
	if _index != INDEX.ACHIEVEMENT:
		_refreshButtonsKeepActive()


## red dot on the reborn tab (at 91.71 % / 95 %): my level reached the next reborn
func _refreshRebornReddot() -> void:
	var d := RebornData.getInstance()
	_reddot(INDEX.REBORN, "reddot_reborn", 0.9171).visible = d.getRequireLevel() > 0 and d.hasRedDot()


## red dot on the titles tab (at 91.71 % / 95 %) until it was opened once
func _refreshPersonalRecordReddot() -> void:
	_reddot(INDEX.PERSONAL_RECORD, "reddot_personal_record", 0.9171).visible = PersonalRecordData.getInstance().checkReddot()


## PERSONAL_RECORD_INFO: red dot, and the titles tab again if it was shown
func _onPersonalRecordUpdate() -> void:
	_refreshPersonalRecordReddot()
	if _loads.get(INDEX.PERSONAL_RECORD, false):
		_personalRecordPanel.syncData()


func _reddot(index: int, dotName: String, px: float) -> TextureRect:
	var btn: Control = _btns[index]
	var dot := btn.get_node_or_null(dotName) as TextureRect
	if dot == null:
		dot = TextureRect.new()
		dot.name = dotName
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.texture = ResMgr.getTexture("common_reddot.png")
		if dot.texture:
			dot.size = dot.texture.get_size()
		dot.position = Vector2(btn.size.x * px, btn.size.y * (1 - 0.95)) - dot.size * 0.5
		btn.add_child(dot)
	return dot


## REBORN_UPDATE_INFO: red dot, and the reborn tab again if it was shown
func _onRebornUpdate() -> void:
	_refreshRebornReddot()
	if _loads.get(INDEX.REBORN, false):
		_rebornPanel.syncData()


func _refreshButtonsKeepActive() -> void:
	var cur := _index
	_refreshButton()
	if cur >= 0 and _btns.has(cur):
		(_btns[cur] as BaseButton).disabled = true
		_panels[cur].visible = true
		InventoryItemUI._setColor(_labels[cur], COLOR_ON)


func _localize() -> void:
	InventoryItemUI._setText(ui("_labelReborn"), Localization.text("txt_reborn"))
	InventoryItemUI._setText(ui("_labelRanking"), Localization.text("txt_personal_profile"))
	InventoryItemUI._setText(ui("_labelAchievement"), Localization.text("txt_achievement"))
	InventoryItemUI._setText(ui("_labelPersonalRecord"), Localization.text("txt_personal_record"))
	for pair in [["_labelRanking", "_btnRanking"], ["_labelReborn", "_btnReborn"], ["_labelAchievement", "_btnAchievement"],
			["_labelPersonalRecord", "_btnPersonalRecord"]]:
		InventoryItemUI._fitWidth(ui(pair[0]), (ui(pair[1]) as Control).size.x - 15)
	if hasUi("_imgTitle"):  # (not in the membership layouts)
		Utility.reloadImageTexture(ui("_imgTitle"), "title_info.png")


## my avatar fills _imgAvatar; tapping it or the change button asks for the avatar list
func _initAvatar() -> void:
	var img: Control = ui("_imgAvatar")
	var sz := img.size * img.scale
	_avatar = Avatar.create(LobbyModule.getInstance().getMyUserInfo().get("avatar", ""), Avatar.AVATAR_TYPE_CIRCLE)
	_avatar.position = img.size * 0.5
	_avatar.adaptWithSize(sz.x, sz.y)
	img.add_child(_avatar)
	var change: Control = ui("_btnChangeAvatar")
	change.get_parent().move_child(change, -1)  # setLocalZOrder(1)
	img.mouse_filter = Control.MOUSE_FILTER_STOP
	img.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			AvatarModule.getInstance().sendGetListAvatarRequest())


func _initChild() -> void:
	var popup: Control = ui("_imgPopup")
	_rankingPanel = RankingPanel.new()
	_rankingPanel.position = Vector2(popup.size.x * 0.5, popup.size.y * (1 - 0.45))
	popup.add_child(_rankingPanel)
	_btns = {INDEX.RANKING: ui("_btnRanking"), INDEX.ACHIEVEMENT: ui("_btnAchievement"), INDEX.REBORN: ui("_btnReborn"),
		INDEX.PERSONAL_RECORD: ui("_btnPersonalRecord")}
	_labels = {INDEX.RANKING: ui("_labelRanking"), INDEX.ACHIEVEMENT: ui("_labelAchievement"), INDEX.REBORN: ui("_labelReborn"),
		INDEX.PERSONAL_RECORD: ui("_labelPersonalRecord")}
	_achievementPanel = AchievementPanel.new()
	_achievementPanel.position = Vector2(popup.size.x * 0.5, popup.size.y * (1 - 0.45))
	popup.add_child(_achievementPanel)
	_rebornPanel = RebornPanel.new()
	_rebornPanel.position = Vector2(popup.size.x * 0.497, popup.size.y * (1 - 0.455))
	popup.add_child(_rebornPanel)
	_personalRecordPanel = PersonalRecordPanel.new()
	_personalRecordPanel.position = Vector2(popup.size.x * 0.49555, popup.size.y * (1 - 0.46))
	popup.add_child(_personalRecordPanel)
	_panels = {INDEX.RANKING: _rankingPanel, INDEX.ACHIEVEMENT: _achievementPanel, INDEX.REBORN: _rebornPanel,
		INDEX.PERSONAL_RECORD: _personalRecordPanel}
	for p in _panels.values():
		p.visible = false


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btnChangeAvatar"):
		AvatarModule.getInstance().sendGetListAvatarRequest()
		return
	for idx in _btns:
		if sender == _btns[idx]:
			_onBtnFeatureClicked(idx)
			return


func _refreshButton() -> void:
	for idx in _btns:
		(_btns[idx] as BaseButton).disabled = false
		InventoryItemUI._setColor(_labels[idx], COLOR_OFF)
	# achievements stay disabled (grey, white text) until ACHIEVEMENT_INFO enabled them
	if not AchievementData.getInstance().isEnable():
		(_btns[INDEX.ACHIEVEMENT] as BaseButton).disabled = true
		(_btns[INDEX.ACHIEVEMENT] as CanvasItem).modulate = Color(0.6, 0.6, 0.6)
		InventoryItemUI._setColor(_labels[INDEX.ACHIEVEMENT], Color.WHITE)
	else:
		(_btns[INDEX.ACHIEVEMENT] as CanvasItem).modulate = Color.WHITE
	for idx in _panels:
		_panels[idx].visible = false


func _onBtnFeatureClicked(index: int) -> void:
	if _index == index:
		return
	if not _panels.has(index):
		PopupManager.showPopupUnavailable()
		return
	_refreshButton()
	_index = index
	(_btns[index] as BaseButton).disabled = true
	_panels[index].visible = true
	InventoryItemUI._setColor(_labels[index], COLOR_ON)
	if not _loads.get(index, false) and _panels[index].has_method(&"syncData"):
		_panels[index].syncData()
	if index == INDEX.ACHIEVEMENT:
		_achievementPanel.checkUnlock()
	elif index == INDEX.PERSONAL_RECORD:
		PersonalRecordData.getInstance().setFirstJoin()
		_refreshPersonalRecordReddot()
		EventBus.dispatchCustomEvent(PersonalRecordNetworkHandler.EVENT_INFO_UPDATED + "_SEEN")
		PersonalRecordNetworkHandler.getInstance().sendPersonalRecordEnterRequest()
	_loads[index] = true


func _onProfileResponse(response) -> void:
	if response and _rankingPanel:
		_rankingPanel.setData(response)
