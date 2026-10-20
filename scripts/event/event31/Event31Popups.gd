## Event31Popups — the Event31 popups (src/game/event/event31/view/): CellGifts (bubble of a cell's gifts),
## InformPopup (Event31PopupInform), Tutorial, ChooseMapPopup, ChooseChestPopup, RewardLayer.
class_name Event31Popups
extends RefCounted


## Event31CellGifts.js (layout Ccs.Event31CellGifts), adopted from Event31Popup._giftDetails: gifts of a cell,
## left / right aligned bubble, hides itself 3 s after showing (setKeepOnHide: only hidden).
class CellGifts extends BaseNode:
	var _hideGen := 0
	var _isShowing := false

	static func adoptFrom(placeholder: Control) -> CellGifts:
		var c := CellGifts.new()
		EventUiUtils.adopt(c, placeholder)
		return c

	func setCellState(state: int) -> void:
		(ui("_txtTips") as Label).text = Localization.text("txt_event31_opened" if state == Event31Data.CELL_STATE.UNLOCKED
			else "txt_event31_hint_open")

	## 0: left, else right
	func setAlign(align: int) -> void:
		EventUiUtils.playTimeline(self, "left" if align == 0 else "right", 1)

	func setGifts(gifts: Array) -> void:
		visible = true
		var panel: Control = ui("_panelGifts")
		for c in panel.get_children():
			c.queue_free()
		var items := []
		for g in gifts:
			var cell := ItemCell.create()
			cell.setID(g.getID())
			cell.setAmount(g.getAmount())
			panel.add_child(cell)
			cell.setItemSize(Vector2(70, 70))
			cell.addBackground("user_info_gift_bar.png", 1.1)
			items.append(cell)
		if items.is_empty():
			return
		var cs: Vector2 = items[0].getContentSize()
		EventUiUtils.layoutGrid(items, panel.size * 0.5, cs.x + 3, cs.y, 4)

	func show_popup() -> void:
		visible = true
		_isShowing = true
		ActionGame.showPopup(_rootNode, _onShowDone)

	func _onShowDone() -> void:
		_isShowing = false
		_hideGen += 1
		var gen := _hideGen
		get_tree().create_timer(3.0).timeout.connect(func():
			if is_instance_valid(self) and gen == _hideGen:
				hide_popup())

	func hide_popup() -> void:
		ActionGame.hidePopup(_rootNode, func(): visible = false)


## Event31InformPopup.js (layout Ccs.Event31PopupInform): message + yes / no, emoticon
class InformPopup extends PopupBehavior:
	var _yesCb: Callable
	var _noCb: Callable

	func _init() -> void:
		super()
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		syncAllChild(Ccs.Event31PopupInform)
		_initBgr()
		(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
		ui("_imgEmo").visible = false
		(ui("_txtYes") as Label).text = Localization.text("txt_ok")
		(ui("_txtNo") as Label).text = Localization.text("txt_decline")
		(ui("_txtTitle") as Label).text = Localization.text("notice_text").to_upper()
		TextUtils.fitTextWidth(ui("_txtNo"), (ui("_btnNo") as Control).size.x)
		TextUtils.fitTextWidth(ui("_txtYes"), (ui("_btnYes") as Control).size.x)

	func onTouchEndEvent(sender: Control) -> void:
		if sender == ui("_btnClose"):
			hide_popup()
		elif sender == ui("_btnYes"):
			if _yesCb.is_valid():
				_yesCb.call()
			hide_popup()
		elif sender == ui("_btnNo"):
			if _noCb.is_valid():
				_noCb.call()
			hide_popup()

	func setYesString(s: String) -> void:
		(ui("_txtYes") as Label).text = s
		TextUtils.fitTextWidth(ui("_txtYes"), (ui("_btnYes") as Control).size.x * 0.9)

	func setNoString(s: String) -> void:
		(ui("_txtNo") as Label).text = s
		TextUtils.fitTextWidth(ui("_txtNo"), (ui("_btnNo") as Control).size.x * 0.9)

	func setYesCallback(cb: Callable) -> void: _yesCb = cb
	func setNoCallback(cb: Callable) -> void: _noCb = cb

	func setMessage(m: String) -> void:
		(ui("_txMessage") as Label).text = m

	func setLayoutOnlyYes() -> void:
		var x := (ui("_imgPopup") as Control).size.x * 0.5
		EventUiUtils.setX(ui("_btnNo"), x)
		EventUiUtils.setX(ui("_btnYes"), x)

	func setEmo(emo: String) -> void:
		var img: TextureRect = ui("_imgEmo")
		img.visible = true
		if emo != "":
			img.texture = ResMgr.getTexture(emo)  # reloadImageTextureWithOldSize


## Event31TutorialPopup.js (Event31Tutorial, layout Ccs.Event31Tutorial)
class Tutorial extends PopupBehavior:
	func _init() -> void:
		super()
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		syncAllChild(Ccs.Event31Tutorial)
		_initPopup()
		GameUtils.initPressableWidget(ui("_btnOk"), _onBtnCloseClicked)
		(ui("_txtTitle") as Label).text = Localization.text("txt_guide")
		(ui("_txtOk") as Label).text = Localization.text("txt_ok")
		_setRich("_txtStep1", Localization.text("txt_e31_tut_1"))
		_setRich("_txtStep2", Localization.text("txt_e31_tut_2"))
		# HtmlTextBuilder(strToken).color("#FFFF00").appendImage("e31_sub_token.png", 0.45)
		var htmlStr := "<font color=#FFFF00>" + Localization.text("txt_e31_sub_token_name") + "</font><img src=e31_sub_token.png scale=0.45 />"
		_setRich("_txtStep3", StrUtils.formatStr(Localization.text("txt_e31_tut_3"), [htmlStr]))

	func _setRich(n: String, t: String) -> void:
		var node: Node = ui(n)
		if node and node.has_method("setString"):
			node.setString(t)
		elif node is Label:
			var rich := CustomRichText.createFromText(node as Label)
			rich.setString(t)

	func onTouchEndEvent(sender: Control) -> void:
		if sender == ui("_btnBack"):
			_onBtnCloseClicked()


## Event31ChooseMapPopup.js (layout Ccs.Event31ChooseMapPopup): pick an island
class ChooseMapPopup extends PopupBehavior:
	var _maps: Array = []
	var _selectedMapId := -1

	static func showPopup(parent: Node) -> ChooseMapPopup:
		if not parent:
			return null
		var popup = parent.get_node_or_null("Event31ChooseMapPopup")
		if not popup:
			popup = ChooseMapPopup.new()
			popup.name = "Event31ChooseMapPopup"
			parent.add_child(popup)
			EventUiUtils.setLocalZOrder(popup, 10)
			popup.show_popup()
		return popup

	func _init() -> void:
		super()
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		syncAllChild(Ccs.Event31ChooseMapPopup)
		_btnClose = ui("_btnClose")
		_initPopup()
		(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
		GameUtils.initPressableWidget(ui("_btnOk"), _onBtnOkClicked)
		(ui("_txtChooseMode") as Label).text = Localization.text("txt_event31_hint_change_mode")
		(ui("_txtTitle") as Label).text = Localization.text("txt_e31_change_map")
		(ui("_txtOk") as Label).text = Localization.text("txt_ok")
		(ui("_txtDesc") as Label).text = Localization.text("txt_event31_change_map_note")
		TextUtils.fitTextWidth(ui("_txtChooseMode"), 285)

	func _ready() -> void:
		super()
		_syncData()

	func onTouchEndEvent(sender: Control) -> void:
		if sender == _btnClose:
			_onBtnCloseClicked()

	func _onBtnOkClicked() -> void:
		checkSendChangeMap()
		_close()

	func checkSendChangeMap() -> void:
		var data := Event31Data.getInstance()
		if _selectedMapId != data.getCurrentMapId():
			if data.canChangeMap():
				Event31NetworkHandler.getInstance().sendEvent31ChangeMapRequest(_selectedMapId)
			else:
				var popup := Event31Popups.showInform()
				if popup:
					popup.setMessage(Localization.text("txt_e31_change_map_fail"))
					popup.setLayoutOnlyYes()

	func _syncData() -> void:
		var node: Control = ui("_nodeMaps")
		for c in node.get_children():
			c.queue_free()
		_maps = []
		var by := 0.0
		for cfg in Event31Data.getInstance().getMapsConfig():
			var w := Event31Parts.MapType.create()
			w.setInfo(cfg)
			w.setDelegate(self)
			node.add_child(w)
			EventUiUtils.setPos(w, Vector2(0, by))
			by -= w.getHeight()
			_maps.append(w)
		setMapSelected(Event31Data.getInstance().getCurrentMapId())

	func setMapSelected(mapID: int) -> void:
		if _selectedMapId == mapID:
			return
		_selectedMapId = mapID
		for m in _maps:
			if m.getMapID() == mapID:
				m.selected()
			else:
				m.unselected()


## Event31ChooseChestPopup.js (layout Ccs.Event31ChooseChestPopup): pick the final reward chest of the map
class ChooseChestPopup extends PopupBehavior:
	var _chests: Array = []
	var _selectedId := -1

	static func showPopup(parent: Node) -> ChooseChestPopup:
		if not parent:
			return null
		var popup = parent.get_node_or_null("Event31ChooseChestPopup")
		if not popup:
			popup = ChooseChestPopup.new()
			popup.name = "Event31ChooseChestPopup"
			parent.add_child(popup)
			EventUiUtils.setLocalZOrder(popup, 10)
			popup.show_popup()
		return popup

	func _init() -> void:
		super()
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		syncAllChild(Ccs.Event31ChooseChestPopup)
		_btnClose = ui("_btnClose")
		_initPopup()
		(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
		GameUtils.initPressableWidget(ui("_btnOk"), _onBtnCloseClicked)
		(ui("_txtTitle") as Label).text = Localization.text("txt_e31_change_chest")
		(ui("_txtChooseGift") as Label).text = Localization.text("txt_event31_hint_change_chest")
		(ui("_txtOk") as Label).text = Localization.text("txt_ok")
		TextUtils.fitTextWidth(ui("_txtChooseGift"), 300)
		setCloseCallback(checkSendChangeChest)

	func _ready() -> void:
		super()
		_syncData()

	func onTouchEndEvent(sender: Control) -> void:
		if sender == _btnClose:
			_onBtnCloseClicked()

	func checkSendChangeChest() -> void:
		if _selectedId != Event31Data.getInstance().getCurrentFinishMapGiftGroup():
			Event31NetworkHandler.getInstance().sendEvent31ChangeFinalGiftRequest(_selectedId)

	func _syncData() -> void:
		var cfg := Event31Data.getInstance().getCurrentMapConfig()
		if not cfg:
			return
		var node: Control = ui("_nodeChests")
		for c in node.get_children():
			c.queue_free()
		_chests = []
		var by := 0.0
		for g in cfg.getFinalRewards():
			var chest := Event31Parts.ChestType.create()
			chest.setInfo(g)
			chest.setDelegate(self)
			node.add_child(chest)
			EventUiUtils.setPos(chest, Vector2(0, by))
			by -= chest.getHeight()
			_chests.append(chest)
		setSelected(Event31Data.getInstance().getCurrentFinishMapGiftGroup())

	func setSelected(id: int) -> void:
		if _selectedId == id:
			return
		_selectedId = id
		for c in _chests:
			if c.getID() == id:
				c.selected()
			else:
				c.unselected()


## Event31ClaimGiftLayer.js (Event31RewardLayer): InboxRewardLayer with the event popup as delegate
class RewardLayer extends InboxRewardLayer:
	const LAYER_NAME := "Event31RewardLayer"

	func getDelegate() -> Object:
		return Event31Module.getInstance().getPopup()

	static func showLayer(items: Array, layerDelegate: Object = null, callback: Callable = Callable()) -> InboxRewardLayer:
		if items.is_empty():
			return null
		var parent := PopupManager.getParentForPopup()
		if parent == null or parent.get_node_or_null(LAYER_NAME):
			return null
		var popup := RewardLayer.new()
		popup.setItems(items)
		popup.setCallback(callback)
		popup.setDelegate(layerDelegate)
		popup.name = LAYER_NAME
		popup.z_index = 10
		parent.add_child(popup)
		popup.show_layer()
		return popup


## Event31InformPopup.show(parent): one inform popup on the event popup (default parent)
static func showInform(parent: Node = null) -> InformPopup:
	if not parent:
		parent = Event31Module.getInstance().getPopup()
	if not parent:
		return null
	var popup = parent.get_node_or_null("Event31InformPopup")
	if not popup:
		popup = InformPopup.new()
		popup.name = "Event31InformPopup"
		parent.add_child(popup)
		EventUiUtils.setLocalZOrder(popup, 10)
		popup.show_popup()
	return popup
