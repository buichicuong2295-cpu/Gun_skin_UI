## NocIndexConfirmPopup — ported from src/game/mini-game/menu/nocindex/view/NocIndexConfirmPopup.js
## (layout Ccs.NocIndexConfirmPopup) Yes / No popup of NocIndex: "the session ends soon" warning before a free
## candle / ranking claim / top up (txt_noc_index_warning_remain_time with the action), or a plain message with one
## button (setSingleOk / setSingleYes). X / tap outside / back = No.
class_name NocIndexConfirmPopup
extends PopupBehavior

const SCENE_NAME := "NocIndexConfirmPopup"
const Z_ORDER := 1030  # JS 10030: above NocIndexRankingRewardsPopup (1020) and NocIndexOfferPopup (1002)

var _yesCb: Callable = Callable()
var _noCb: Callable = Callable()


static func create() -> NocIndexConfirmPopup:
	var p := NocIndexConfirmPopup.new()
	p.syncAllChild(Ccs.NocIndexConfirmPopup)
	p._initPopup(180)
	NocIndexUi.pressable(p.ui("_layoutYes"), p._onYesPressed)
	NocIndexUi.pressable(p.ui("_layoutNo"), p._onNoPressed)
	return p


## a "session ends soon" confirm for one action
static func showRemainTimeConfirm(actionKey: String, yesCb: Callable, noCb: Callable = Callable()) -> NocIndexConfirmPopup:
	var p := create()
	p.setActionKey(actionKey)
	p.setYesCallback(yesCb)
	p.setNoCallback(noCb)
	p.showPopup()
	return p


func setYesCallback(cb: Callable) -> void: _yesCb = cb
func setNoCallback(cb: Callable) -> void: _noCb = cb


func setActionKey(actionKey: String) -> void:
	var action := Localization.text(actionKey) if actionKey != "" else ""
	ui("_txtDesc").setString(StrUtils.formatStr(Localization.text("txt_noc_index_warning_remain_time"), [action]))


func setMessage(text: String) -> void:
	ui("_txtDesc").setString(text)


## one "OK" button in the middle that only closes
func setSingleOk() -> void:
	(ui("_layoutYes") as Control).visible = false
	_yesCb = Callable()
	_noCb = Callable()
	(ui("_txtNo") as Label).text = Localization.text("txt_ok")
	_centerX(ui("_layoutNo"))


## one "Đồng ý" (Yes) button in the middle; refusing = X / outside / back
func setSingleYes() -> void:
	(ui("_layoutNo") as Control).visible = false
	(ui("_txtYes") as Label).text = Localization.text("txt_accept")
	_centerX(ui("_layoutYes"))


## LayoutComponent.setPositionPercentX(0.5)
func _centerX(c: Control) -> void:
	var w := c.offset_right - c.offset_left
	c.anchor_left = 0.5
	c.anchor_right = 0.5
	c.offset_left = -c.pivot_offset.x
	c.offset_right = c.offset_left + w


## close then run cb (not while the show / hide animation plays)
func _dismiss(cb: Callable) -> void:
	if _isShowing or _isHiding:
		return
	_close()
	if cb.is_valid():
		cb.call()


func _onYesPressed() -> void: _dismiss(_yesCb)
func _onNoPressed() -> void: _dismiss(_noCb)
func _onBtnCloseClicked() -> void: _dismiss(_noCb)


## the NocIndex scene, else the popup layer (the running scene): the embedded ranking tab has no NocIndex scene
static func getPopupParent() -> Node:
	var parent := NocIndexManager.getInstance().getScene()
	if is_instance_valid(parent):
		return parent
	parent = PopupManager.getParentForPopup()
	return parent if is_instance_valid(parent) else null


## in the NocIndex scene (replacing an older one)
func showPopup() -> void:
	var parent := getPopupParent()
	if not is_instance_valid(parent):
		return
	var old := parent.get_node_or_null(SCENE_NAME)
	if old:
		old.name = SCENE_NAME + "_old"
		old.queue_free()
	name = SCENE_NAME
	z_index = Z_ORDER
	parent.add_child(self)
	show_popup()
