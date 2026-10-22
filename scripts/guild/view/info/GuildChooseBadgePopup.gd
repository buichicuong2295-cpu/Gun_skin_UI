## GuildChooseBadgePopup — ported from src/game/guild/view/guild-info/GuildChooseBadgePopup.js (layout
## Ccs.GuildChooseBadge): the badges (GuildBadge, 5 per row) in a panel hanging from a point (show_at, Cocos world
## point = the panel's top centre); a tap chooses the badge (frame + tick) and tells the delegate
## (GuildInfoPopup.setGuildBadgeIcon). Light background (alpha 60), closes on a tap outside.
class_name GuildChooseBadgePopup
extends PopupBehavior

const MAX_COL := 5

var _badges: Array = []  # GuildBadge
var _index := 0
var _delegate = null  # GuildInfoPopup
var _imgPanel: Control
var _imgBox: Control
var _imgChoosen: Control
var _imgTick: Control


static func create() -> GuildChooseBadgePopup:
	return GuildChooseBadgePopup.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.GuildChooseBadge)
	_imgPanel = ui("_imgPanel")
	_imgBox = ui("_imgBox")
	_imgChoosen = ui("_imgChoosen")
	_imgTick = ui("_imgTick")
	_btnClose = ui("_btnClose")
	_initPopup(60)
	_imgPanel.mouse_filter = Control.MOUSE_FILTER_STOP  # enableTouched
	_imgChoosen.visible = false
	(ui("_txtNote") as Label).text = Localization.text("txt_choose_badge_note")


func _syncData() -> void:
	var badges := GuildUtils.getListBadge()
	var nRow := roundi(float(badges.size()) / MAX_COL)
	for b in badges:
		var badge := GuildBadge.create()
		badge.setBadge(b)
		badge.setOnTouchedFunc(onChooseBadge)
		_badges.append(badge)
		_imgBox.add_child(badge)
	_imgBox.move_child(_imgTick, -1)  # setLocalZOrder(1)
	_layout(nRow)


## the panel / box grow (downward) with the rows; badges from (12 %, top - 50), 102.5 x 98 apart
func _layout(nRow: int) -> void:
	if nRow <= 0:
		return
	var boxHeight := 100.0
	var popupHeight := 170.0
	var rowHeight := 100.0
	UIUtils.setCocosHeight(_imgPanel, popupHeight + (nRow - 1) * rowHeight)
	_imgBox.offset_bottom = _imgBox.offset_top + boxHeight + (nRow - 1) * rowHeight  # top kept (stretched in x)
	UIUtils.setCocosY(ui("_txtNote"), 15)
	UIUtils.setCocosY(_imgBox, _imgPanel.size.y - 25)
	UIUtils.setCocosY(_btnClose, _imgPanel.size.y - 10)
	var bx := _imgBox.size.x * 0.12
	var by := _imgBox.size.y - 50
	var dx := 102.5
	var dy := -98.0
	for i in _badges.size():
		var badge: GuildBadge = _badges[i]
		var col := i % MAX_COL
		var row := i / MAX_COL
		badge.position = UIUtils.cocosToLocal(_imgBox, Vector2(bx + col * dx, by + row * dy))
		if badge.getBadgeIndex() == _index:
			onChooseBadge(badge)


func onChooseBadge(badge: GuildBadge) -> void:
	if badge == null:
		return
	_imgChoosen.visible = true
	var p := Vector2(badge.position.x, _imgBox.size.y - badge.position.y)  # the badge's Cocos position
	UIUtils.setCocosPosition(_imgTick, p)
	UIUtils.setCocosPosition(_imgChoosen, p)
	if _delegate and _delegate.has_method(&"setGuildBadgeIcon"):
		_delegate.setGuildBadgeIcon(badge.getBadgeIndex())


func setBadgeIndex(index: int) -> void:
	_index = index
	for badge in _badges:
		if badge and badge.getBadgeIndex() == index:
			onChooseBadge(badge)


func setDelegate(delegate) -> void:
	_delegate = delegate


## show(position): the panel's top centre at that Cocos world point
func show_at(pos: Vector2) -> void:
	_rootNode.position = Vector2(pos.x, GameUtils.getWinSize(self).y - pos.y)
	show_popup()


func getBadges() -> Array:
	return _badges


## onEnter
func _ready() -> void:
	super()
	_syncData()


func _exit_tree() -> void:
	if _delegate and is_instance_valid(_delegate):
		_delegate._chooseBadgePopup = null
