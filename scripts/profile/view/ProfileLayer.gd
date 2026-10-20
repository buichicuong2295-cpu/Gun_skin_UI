## ProfileLayer — ported from src/game/profile/ProfileLayer.js (layout Res.PROFILE_LAYER_CCS)
## Profile popup: my avatar (tap or the change button -> LIST_AVATAR -> AvatarPopup), 4 tabs: personal profile
## (RankingPanel: medals), achievements, reborn, personal records; active tab = disabled button + dark text.
## ProfileLayer.showLayer(index) / ProfileLayer.hideLayer() like the JS show / hide statics.
## TODO(GĐ3): AchievementPanel, RebornPanel, PersonalRecordPanel (their tabs show "coming soon" for now) and their
##            red dots, ProfileLayerWithMemberShip (membership card frame), claim item layer of achievements.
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


static func showLayer(index: int = INDEX.RANKING) -> ProfileLayer:
	var parent := PopupManager.getParentForPopup()
	if parent == null:
		return null
	var layer := parent.get_node_or_null("ProfileLayer") as ProfileLayer
	if layer:
		layer.show_popup()
	else:
		layer = ProfileLayer.new()
		PopupManager.showLayer(layer, "ProfileLayer", parent)
	layer._onBtnFeatureClicked(index)
	ProfileModule.getInstance().sendProfileRequest()
	return layer


static func hideLayer() -> void:
	var parent := PopupManager.getParentForPopup()
	var p := parent.get_node_or_null("ProfileLayer") if parent else null
	if p:
		p.queue_free()


func _init() -> void:
	super()
	syncAllChild(Res.PROFILE_LAYER_CCS)
	_initPopup()
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	_initAvatar()
	_initChild()
	_localize()


func _ready() -> void:
	super()
	EventBus.addListenerToNode(self, CustomEvent.PROFILE_ACHIEVEMENT_RESPONSE, _onProfileResponse)
	EventBus.addListenerToNode(self, AvatarModule.EVENT_MY_AVATAR_CHANGED, func(url): _avatar.updateAvatar(url))


func _localize() -> void:
	InventoryItemUI._setText(ui("_labelReborn"), Localization.text("txt_reborn"))
	InventoryItemUI._setText(ui("_labelRanking"), Localization.text("txt_personal_profile"))
	InventoryItemUI._setText(ui("_labelAchievement"), Localization.text("txt_achievement"))
	InventoryItemUI._setText(ui("_labelPersonalRecord"), Localization.text("txt_personal_record"))
	for pair in [["_labelRanking", "_btnRanking"], ["_labelReborn", "_btnReborn"], ["_labelAchievement", "_btnAchievement"],
			["_labelPersonalRecord", "_btnPersonalRecord"]]:
		InventoryItemUI._fitWidth(ui(pair[0]), (ui(pair[1]) as Control).size.x - 15)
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
	_panels = {INDEX.RANKING: _rankingPanel}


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
	_loads[index] = true


func _onProfileResponse(response) -> void:
	if response and _rankingPanel:
		_rankingPanel.setData(response)
