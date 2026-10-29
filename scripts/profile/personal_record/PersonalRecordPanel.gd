## PersonalRecordPanel — ported from src/game/profile/personal-record/view/PersonalRecordPanel.js
## (layout Res.PERSONAL_RECORD_PANEL_CCS): titles tab of the profile: renew date, record rows (ScrollList over
## _listMilestone; shown title first), total buffs, album button (PersonalRecordAlbumPopup), "choose a title" hint;
## records got since the last look pop up in PersonalRecordCongratulationPopup. No record: "coming soon".
## The node's origin is the layout's origin.
## The album button: ShaderUtils.lightSweep, a hint hand until the album is first opened (TUTORIAL_ALBUM_POPUP).
class_name PersonalRecordPanel
extends BaseNode

const Z_ORDER_HINT := 12
const HINT_AUTO_HIDE := 4.0

var _milestones: Array = []  # PersonalRecordMilestone
var _scroll: ScrollList = null
var _hint: ItemHint = null
var _txtAttributes: HtmlText = null
var _albumPopup: PersonalRecordAlbumPopup = null
var _congratulationPopup: PersonalRecordCongratulationPopup = null
var _hintAlbum: Control = null


func _init() -> void:
	super()
	syncAllChild(Res.PERSONAL_RECORD_PANEL_CCS)
	var list: Control = ui("_listMilestone")
	_scroll = ScrollList.new()
	_scroll.separation = 0
	_scroll.size = list.size
	_scroll.item_align = ScrollList.ItemAlign.CENTER
	list.add_child(_scroll)
	_scroll.item_clicked.connect(_onItemClicked)
	_txtAttributes = HtmlText.createFromText(ui("_txtAttributes"), true)
	var album: Control = ui("_btnAlbum")
	album.mouse_filter = Control.MOUSE_FILTER_STOP
	album.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			album.scale = Vector2.ONE * (0.9 if e.pressed else 1.0)
			if not e.pressed:
				_onBtnSelectTitleClicked())
	ShaderUtils.lightSweep(album)
	if not UserData.getBoolFromKey("TUTORIAL_ALBUM_POPUP", false):
		_hintAlbum = UIUtils.addHintHand(album.get_parent(), album.position + UIUtils.pivotOf(album))
	_hint = ItemHint.create()
	_hint.visible = false
	_hint.z_index = Z_ORDER_HINT
	add_child(_hint)
	InventoryItemUI._setText(ui("_txtChooseTitle"), Localization.text("txt_choose_title"))
	InventoryItemUI._fitWidth(ui("_txtChooseTitle"), 385)
	ui("_txtChooseTitle").visible = false  # hidden in the csd (VisibleForFrame="False"), the JS never shows it
	InventoryItemUI._setText(ui("_txtComingSoon"), Localization.text("coming_soon_text"))
	InventoryItemUI._fitWidth(ui("_txtComingSoon"), 450)


func _ready() -> void:
	EventBus.addListenerToNode(self, CustomEvent.ON_CHANGE_TITLE_RECORD, func(_v): _onChangeTitleRecord())


func syncData() -> void:
	if not _scroll.is_inside_tree():
		syncData.call_deferred()
		return
	var data := PersonalRecordData.getInstance()
	data.sortMilestones()
	var available := data.isAvailable()
	ui("_nodeNoFeature").visible = not available
	_txtAttributes.visible = available
	for n in ["_txtRecordRenew", "_btnAlbum"]:
		ui(n).visible = available
	if not available:
		if _hintAlbum:
			_hintAlbum.visible = false
		return
	_syncMilestones(data.getMilestones())
	_syncState(data.getPersonalRecordShowOff())
	_syncAttributes(data.getAttributesText())
	_syncRecordRenewTime(data.getRenewTimeText())
	_syncNewRecord(data)


func _syncMilestones(milestones: Array) -> void:
	_milestones = []
	for item in _scroll.get_items():
		item.queue_free()
	_scroll.clear_items()
	for m in milestones:
		var slot := Control.new()
		slot.custom_minimum_size = PersonalRecordMilestone.SLOT_SIZE
		slot.size = PersonalRecordMilestone.SLOT_SIZE
		var row := PersonalRecordMilestone.create()
		row.setInfo(m)
		row.setHintDelegate(self)
		slot.add_child(row)
		row.position = PersonalRecordMilestone.SLOT_SIZE * 0.5
		_milestones.append(row)
		_scroll.add_item(slot)


func _onItemClicked(item: Control) -> void:
	for c in item.get_children():
		if c is PersonalRecordMilestone:
			c.onClicked()


func _getMilestone(id: int) -> PersonalRecordMilestone:
	for m in _milestones:
		if m and m.getID() == id:
			return m
	return null


func _syncState(id: int) -> void:
	var m := _getMilestone(id)
	if m:
		m.setState(PersonalRecordMilestone.STATE.ACTIVE)


func _syncAttributes(attText: String) -> void:
	var fmt := "<font outline=#000000,2 size=27 color=#FFFFFF> {1} </font> <font outline=#551203,3 size=27 color=#FFFF00> {2} </font>"
	_txtAttributes.setString(fmt.replace("{1}", Localization.text("txt_total") + ": ").replace("{2}", attText))


func _syncRecordRenewTime(timeText: String) -> void:
	InventoryItemUI._setText(ui("_txtRecordRenew"), Localization.text("TXT_RECORD_NEXT_RESET").replace("{time}", timeText))
	InventoryItemUI._fitWidth(ui("_txtRecordRenew"), 500)


func _syncNewRecord(data: PersonalRecordData) -> void:
	if data.getNewRecords().is_empty():
		return
	if not is_instance_valid(_congratulationPopup):
		_congratulationPopup = PersonalRecordCongratulationPopup.new()
		_congratulationPopup.setKeepOnHide(true)
		_congratulationPopup.z_index = 11
		_getParentShowPopup().add_child(_congratulationPopup)
	_congratulationPopup.setData(data)
	_congratulationPopup.show_popup()


func _onChangeTitleRecord() -> void:
	for m in _milestones:
		if m and m.getState() == PersonalRecordMilestone.STATE.ACTIVE:
			m.setState(PersonalRecordMilestone.STATE.DEACTIVE)
			break
	var sel := _getMilestone(PersonalRecordData.getInstance().getPersonalRecordShowOff())
	if sel:
		sel.setState(PersonalRecordMilestone.STATE.ACTIVE)


## hint of a record over its medal
func showRecordHint(node: PersonalRecordIcon, data: PersonalRecordData.Milestone) -> void:
	if data == null:
		return
	_hint.resetItemID()
	_hint.global_position = node.get_global_transform_with_canvas().origin
	_hint.autoLayout(node.getIconSize().y * 0.5)
	_hint.show_hint(ItemConstants.ITEM_ID.UNKNOWN, HINT_AUTO_HIDE)
	_hint.setItemNameKey("txt_personal_record_title_" + str(data.getID()))
	_hint.setItemDescription(data.getDescriptionText() if data.isLock() else data.getAlbumDescriptionText())


## profile hidden: the progress bars fade
func hidePanel() -> void:
	for m in _milestones:
		if m:
			m.hideProgress()


## popups cover the profile (JS: added to the panel at the screen origin)
func _getParentShowPopup() -> Node:
	var p := get_parent()
	while p and not (p is ProfileLayer):
		p = p.get_parent()
	return p if p else PopupManager.getParentForPopup()


func _onBtnSelectTitleClicked() -> void:
	if _hintAlbum:
		UserData.setBoolFromKey("TUTORIAL_ALBUM_POPUP", true)
		_hintAlbum.queue_free()
		_hintAlbum = null
	if is_instance_valid(_albumPopup):
		_albumPopup.show_popup()
		return
	_albumPopup = PersonalRecordAlbumPopup.new()
	_albumPopup.setKeepOnHide(true)
	_albumPopup.z_index = 10
	PopupManager.showLayer(_albumPopup, "PersonalRecordAlbumPopup", _getParentShowPopup())
