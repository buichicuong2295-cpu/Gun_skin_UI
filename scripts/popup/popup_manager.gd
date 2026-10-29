## PopupManager — ported core of src/popup/PopupManager.js
## Popups are children of the running scene (getParentForPopup) and die with it, like Cocos.
## Feature popups (out of gold, maintaining, ...) are added here as their modules are ported.
class_name PopupManager
extends RefCounted

const POPUP_ZORDER := 100  # GameTuning.POPUP_ZODER (above screen content)
const SYSTEM_POPUP_CANVAS_LAYER := 110  # getPopupLayer: above ProcessingLayer (100) / NotificationLayer (90)

static var _showedPopups: Array = []
static var _popupLayer: CanvasLayer = null


static func clearOnLogin() -> void:
	_showedPopups.clear()


static func markPopup(id: Variant) -> void:
	_showedPopups.append(id)


static func canPopup(id: Variant) -> bool:
	return not _showedPopups.has(id)


static func getParentForPopup() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.current_scene if tree else null


static func hidePopup(popup_name: String) -> void:
	var parent := getParentForPopup()
	if parent:
		var p := parent.get_node_or_null(NodePath(popup_name))
		if p:
			p.queue_free()


## inform(message, emo, onOk): always creates a new popup
static func inform(message: String, emo: String = "", on_ok: Callable = Callable()) -> PopupInformWithEmo:
	var parent := getParentForPopup()
	if parent == null:
		return null
	var popup := PopupInformWithEmo.new()
	_add(parent, popup, "")
	popup.setMessage(message)
	popup.setEmo(emo)
	if on_ok.is_valid():
		popup.setOkFunc(on_ok)
	popup.runActionAppear()
	return popup


static func showPopupUnavailable() -> void:
	inform(Localization.text("not_yet_available"), Emoticon.random(Emoticon.GROUP_NEGATIVE))


## ok ("buy more") -> the buy popups (PopupRuleManager.popupBankruptFromUserAction, no out-of-gold popup again)
static func showPopupOutOfGold(extra_callback: Callable = Callable()) -> void:
	var parent := getParentForPopup()
	if parent == null or parent.has_node("popup_out_of_gold"):
		return
	var popup := PopupInformWithEmo.new()
	_add(parent, popup, "popup_out_of_gold")
	popup.runActionAppear()
	popup.setBtnCloseVisible(true)
	popup.setEmo("emo_10.png")
	popup.setMessage(Localization.text("txt_out_of_gold"))
	popup.setButtonText(Localization.text("TXT_BUY_MORE"))
	popup.setOkFunc(func():
		if extra_callback.is_valid():
			extra_callback.call()
		PopupRuleManager.clearSession()
		PopupRuleManager.setResourceId(ItemConstants.ITEM_ID.GOLD)
		PopupRuleManager.popupBankruptFromUserAction(true))


## yes ("buy more") -> the buy popups (PopupRuleManager.popupBankruptFromUserAction, the gem as the resource)
static func showPopupOutOfGem(extra_callback: Callable = Callable()) -> void:
	var parent := getParentForPopup()
	if parent == null or parent.has_node("popup_out_of_gem"):
		return
	var popup := PopupConfirmWithEmo.new()
	_add(parent, popup, "popup_out_of_gem")
	popup.runActionAppear()
	popup.setBtnCloseVisible(true)
	popup.setEmo("emo_10.png")
	popup.setMessage(Localization.text("txt_out_of_gem"))
	popup.setStringYes(Localization.text("TXT_BUY_MORE"))
	popup.setYesFunc(func():
		if extra_callback.is_valid():
			extra_callback.call()
		PopupRuleManager.clearSession()
		PopupRuleManager.setResourceId(ItemConstants.ITEM_ID.GEM)
		PopupRuleManager.popupBankruptFromUserAction(true))
	popup.setStringNo(Localization.text("TXT_SHOOT_FISH"))
	popup.setNoFunc(func(): RoomModule.getInstance().checkGoToFreemode())


static func showPopupOutOfMedal() -> void:
	var parent := getParentForPopup()
	if parent == null or parent.has_node("popup_out_of_medal"):
		return
	var popup := PopupConfirmWithEmo.new()
	_add(parent, popup, "popup_out_of_medal")
	popup.runActionAppear()
	popup.setBtnCloseVisible(true)
	popup.setEmo("emo_10.png")
	popup.setMessage(Localization.text("TXT_NOT_ENOUGH_MEDAL"))
	popup.setBtnNoVisible(false)
	popup.setStringYes(Localization.text("txt_ok"))


static func showPopupNotEnoughCurrency(item_id: int) -> void:
	match item_id:
		ItemUtils.ITEM_ID_GOLD:
			showPopupOutOfGold()
		ItemUtils.ITEM_ID_GEM:
			showPopupOutOfGem()
		ItemUtils.ITEM_ID_MEDAL:
			showPopupOutOfMedal()


static func showPopupSomethingWentWrong(error_code: int) -> void:
	var popup := showPopupInform("", "emo_9.png", false, "showPopupSomethingWentWrong")
	if popup:
		popup.setMessage(Localization.text("TXT_SOMETHING_WENT_WRONG") + " (" + str(error_code) + ")")


## showPopupInform(messageKey, emo, useKey, name, okFunc): one popup per name
static func showPopupInform(message_key: String, emo: String = "", use_key: bool = true, popup_name: String = "", ok_func: Callable = Callable()) -> PopupInformWithEmo:
	if popup_name == "":
		popup_name = message_key
	var parent := getParentForPopup()
	if parent == null or parent.has_node(NodePath(popup_name.validate_node_name())):
		return null
	var popup := PopupInformWithEmo.new()
	_add(parent, popup, popup_name)
	popup.runActionAppear()
	popup.setEmo(emo)
	popup.setMessage(Localization.text(message_key) if use_key else message_key)
	popup.setOkFunc(ok_func)
	return popup


static func alert(message: String, emo: String = "") -> void:
	showPopupInform(message, emo)


static func popupInform(message: String, emo: String = "") -> PopupInformWithEmo:
	return inform(message, emo)


## getPopupLayer: the JS PopupLayer (RootScene ZORDER.POPUP, above the root layer and every sub popup / reward layer)
## for the system popups (lost connection). A CanvasLayer on the root above every screen, the notification layer
## (90) and the processing layer (100), so it draws and takes the input above everything and survives a scene
## change (between two screens too); created on first use.
static func getPopupLayer() -> CanvasLayer:
	if is_instance_valid(_popupLayer):
		return _popupLayer
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	_popupLayer = CanvasLayer.new()
	_popupLayer.name = "SystemPopupLayer"
	_popupLayer.layer = SYSTEM_POPUP_CANVAS_LAYER
	tree.root.add_child(_popupLayer)
	return _popupLayer


## showPopupDisconnected: "lost connection" + "reconnect" (no close button), once; the reconnect logs in again
## with the same session (Net.reconnect). On the popup layer (getPopupLayer), above every popup / layer of any
## screen; a connection made again without it (the app back from the background) removes it.
static func showPopupDisconnected() -> PopupInformWithEmo:
	var parent := getPopupLayer()
	if parent == null or parent.get_node_or_null("POPUP_DISCONNECTED") != null:
		return null
	SystemManager.hideProcessing()
	var popup := PopupInformWithEmo.new()
	_add(parent, popup, "POPUP_DISCONNECTED")
	var onConnected := func(isSuccess: bool):
		if isSuccess and is_instance_valid(popup) and not popup.is_queued_for_deletion():
			popup.runActionDisappear()
	Net.connected.connect(onConnected)
	popup.tree_exiting.connect(func():
		if Net.connected.is_connected(onConnected):
			Net.connected.disconnect(onConnected), CONNECT_ONE_SHOT)
	popup.setBtnCloseVisible(false)
	popup.setEmo("emo_10.png")
	popup.setMessage(Localization.text("TXT_DISCONNECTED"))
	popup.setButtonText(Localization.text("reconnect_text"))
	popup.setOkFunc(func(): Net.reconnect())
	popup.runActionAppear()
	return popup


## popupLoginFailed(strError, callback): "try again", the callback when the popup hides
static func popupLoginFailed(strError: String, callback: Callable = Callable()) -> PopupInformWithEmo:
	var popup := inform(Localization.text("TXT_LOGIN_FAILED") + "\n" + strError, "emo_2.png")  # JS popupInform always shows emo_2
	if popup:
		popup.setHideCallback(callback)
		popup.setButtonText(Localization.text("try_text"))
	return popup


## popupLoginFBGGFailed(strError, callback): "try again" runs the callback, the close button just closes
static func popupLoginFBGGFailed(strError: String, callback: Callable = Callable()) -> PopupInformWithEmo:
	var popup := inform(Localization.text("TXT_LOGIN_FAILED") + "\n" + strError, "emo_2.png")  # JS popupInform always shows emo_2
	if popup:
		popup.setOkFunc(callback)
		popup.setButtonText(Localization.text("try_text"))
		popup.setBtnCloseVisible(true)
	return popup


## showPopupConfirm(name, message, emo, yesCallback, noCallBack): returns the existing one if already shown
static func showPopupConfirm(popup_name: String, message: String, emo: String = "", yes_callback: Callable = Callable(), no_callback: Callable = Callable()) -> PopupConfirmWithEmo:
	var parent := getParentForPopup()
	if parent == null:
		return null
	var existing := parent.get_node_or_null(NodePath(popup_name.validate_node_name()))
	if existing is PopupConfirmWithEmo:
		return existing
	var popup := PopupConfirmWithEmo.new()
	_add(parent, popup, popup_name)
	popup.setBtnCloseVisible(true)
	popup.setMessage(message)
	popup.setEmo(emo)
	popup.setYesFunc(yes_callback)
	popup.setNoFunc(no_callback)
	popup.runActionAppear()
	return popup


## showLayer(layer, name, parent): add + show() when the layer has it
static func showLayer(layer: Node, layer_name: String = "", parent: Node = null) -> Node:
	parent = parent if parent else getParentForPopup()
	if parent == null or not is_instance_valid(layer):
		return null
	_add(parent, layer, layer_name)
	if layer.has_method(&"show_popup"):
		layer.call(&"show_popup")
	return layer


## showLayerClass(popupClass, name, checkExist, parent)
static func showLayerClass(popup_class: GDScript, layer_name: String = "", check_exist: bool = false, parent: Node = null) -> Node:
	parent = parent if parent else getParentForPopup()
	if parent == null or popup_class == null:
		return null
	if check_exist and layer_name != "":
		var existing := parent.get_node_or_null(NodePath(layer_name.validate_node_name()))
		if is_instance_valid(existing):
			return existing
	var popup: Node = popup_class.new()
	return showLayer(popup, layer_name, parent)


static func _add(parent: Node, popup: Node, popup_name: String) -> void:
	if popup_name != "":
		popup.name = popup_name.validate_node_name()
	if popup is CanvasItem:
		(popup as CanvasItem).z_index = POPUP_ZORDER
	parent.add_child(popup)


## Cocos touches go to the node drawn on top (zOrder, then arrival); Godot GUI input follows the tree order whatever
## the z_index: a popup drawn above (z_index) but added before a sibling of a lower z (a lobby popup at POPUP_ZORDER
## under a SUB_POPUP_ZORDER reward layer) gets no tap where that sibling covers it, it looks stuck. keepInputAbove:
## the siblings of a lower z_index added after the popup (while it is in the tree) are moved before it; the draw
## order does not change (z_index first), only the input follows it.
static func keepInputAbove(popup: CanvasItem) -> void:
	var parent := popup.get_parent() if is_instance_valid(popup) else null
	if parent == null:
		return
	var onChild := func(_child: Node):
		(func():
			if is_instance_valid(popup) and popup.get_parent() == parent:
				_moveLowerSiblingsBefore(popup)).call_deferred()
	parent.child_entered_tree.connect(onChild)
	popup.tree_exiting.connect(func():
		if is_instance_valid(parent) and parent.child_entered_tree.is_connected(onChild):
			parent.child_entered_tree.disconnect(onChild), CONNECT_ONE_SHOT)
	_moveLowerSiblingsBefore(popup)


static func _moveLowerSiblingsBefore(popup: CanvasItem) -> void:
	var parent := popup.get_parent()
	if parent == null or popup.is_queued_for_deletion():
		return
	var lower := []
	for i in range(popup.get_index() + 1, parent.get_child_count()):
		var c := parent.get_child(i)
		if c is CanvasItem and (c as CanvasItem).z_index < popup.z_index:
			lower.append(c)
	for c in lower:
		parent.move_child(c, popup.get_index())
