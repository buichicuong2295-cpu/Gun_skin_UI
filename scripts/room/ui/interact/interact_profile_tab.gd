## InteractProfileTab — src/game/room/ui/interact/InteractProfileTab.js (layout _ccs.InteractProfileTab): the
## profile of the selected player in the interact popup, in a ScrollList (Cocos ccui.ScrollView: drag, inertia, bounce,
## a drag from a button cancels its press): reborn badge + name, the 3 VIP icons (grey when
## not owned), the guild (badge, league medal, name; join / invite buttons), the permanent gun skins (INGAME_PROFILE_INFO
## permanentSkins, 4 a row) and the ranking medals (5 a row). Frames without content are hidden and the frames stack
## under the top bases (_layoutDynamicFrames). The medal / skin cells are made once and reused (_createCellPool),
## the new ones spread over the frames (a few a frame) so weak phones don't stall on a big profile.
## TODO(GĐ2): VIP data of my own purchases, secret skin order
class_name InteractProfileTab
extends BaseNode

const CCS := "res://scenes/ccs/game/freemode/interact/InteractProfileTab.tscn"
const MEDAL_FRAME_MARGIN_X := 14.0
const MEDAL_FRAME_GAP_Y := 10.0
const GRID_LEFT_PAD := 24.0
const SCROLL_BOTTOM_PADDING := 24.0
const TAP_SLOP := 10.0  # a press that moved more is a drag of the list, not a tap on a hint
const SKIN_CELL_SCALE := 0.72
const SKIN_CELL_DX := 110.0
const SKIN_CELL_DY := 150.0
const SKIN_BODY_MARGIN_TOP := 40.0
const SKIN_BODY_MARGIN_BOTTOM := 24.0
const SKIN_CELLS_NEW_PER_FRAME := 8  # 2 rows: enough to fill the visible part of the frame at once
const MEDAL_CELLS_NEW_PER_FRAME := 10  # 2 rows
const VIP_ICONS := {1: "icon_vip_gold_small.png", 2: "icon_vip_platinum_small.png", 3: "icon_vip_diamond_small.png"}
const VIP_BITMAP := {1: 1, 2: 2, 3: 4}  # VipConstants.TYPE -> VIP_BITMAP

var _scrollView: ScrollContainer  # the layout's (hidden, native scroll off): its rect is the list's
var _scroll: ScrollList
var _content: Control
var _pnl: Control
var _imgBaseRebornGuild: Control
var _imgFrameSkin: Control
var _imgFrameMedal: Control
var _info = null
var _imgRank: Node = null
var _vipIcons: Array = []
var _skins: Array = []  # every skin cell made (_skinPool.cells)
var _medals: Array = []  # every medal cell made (_medalPool.cells)
var _skinPool: Dictionary
var _medalPool: Dictionary
var _skinFrameDesignH := 0.0
var _medalFrameDesignH := 0.0
var _id := -1
var _guildId := 0
var _guildName := ""
var _guildMedal := 0


func _init() -> void:
	super()
	name = "_profileTab"
	syncAllChild(CCS)
	_scrollView = ui("_scrollView")
	_content = ui("_scrollView_Content")
	_initScroll()
	_pnl = ui("_pnl")
	_imgBaseRebornGuild = ui("_imgBaseRebornGuild")
	_imgFrameSkin = ui("_imgFrameSkin")
	_imgFrameMedal = ui("_imgFrameMedal")
	_skinFrameDesignH = _imgFrameSkin.offset_bottom - _imgFrameSkin.offset_top
	_medalFrameDesignH = _imgFrameMedal.offset_bottom - _imgFrameMedal.offset_top
	_medalPool = _createCellPool(_imgFrameMedal, _createMedalCell, _applyMedalCell, MEDAL_CELLS_NEW_PER_FRAME)
	_skinPool = _createCellPool(_imgFrameSkin, _createSkinCell, _applySkinCell, SKIN_CELLS_NEW_PER_FRAME)
	_medals = _medalPool["cells"]
	_skins = _skinPool["cells"]
	set_process(false)
	for n in ["_btnJoinGuild", "_btnInviteGuild"]:
		if hasUi(n):
			(ui(n) as CanvasItem).visible = false
	if hasUi("_btnJoinGuild"):  # _initEvents
		(ui("_btnJoinGuild") as BaseButton).pressed.connect(_onBtnJoinGuildClicked)
	if hasUi("_btnInviteGuild"):
		(ui("_btnInviteGuild") as BaseButton).pressed.connect(_onBtnInviteGuildClicked)
	_addTextHint(ui("_imgBaseReborn"), "txt_reborn", func(): return Localization.text("txt_profile_desc_reborn"))
	_addTextHint(ui("_imgBaseGuild"), "txt_guild", _getGuildDesc)


## the layout's ScrollContainer stays (native scroll off, hidden); its content moves into a ScrollList at the same
## place (the list makes its own content node on ready); the content's size changes lay the list out again
func _initScroll() -> void:
	_scrollView.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scrollView.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll = ScrollList.new()
	_scroll.name = "_scrollList"
	_scroll.separation = 0
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		_scroll.set_anchor(side, _scrollView.get_anchor(side))
		_scroll.set_offset(side, _scrollView.get_offset(side))
	_scroll.pivot_offset = _scrollView.pivot_offset
	_scrollView.add_sibling(_scroll)
	_scrollView.visible = false
	_scrollView.remove_child(_content)
	_content.owner = null
	_content.position = Vector2.ZERO
	_scroll.ready.connect(func(): _scroll.add_item(_content), CONNECT_ONE_SHOT)
	_content.resized.connect(_scroll._queueRelayout)


func setInfo(info: Dictionary) -> void:
	_info = info
	var uid: int = info["userId"]
	var profile: Dictionary = RoomModule.getInstance().getPlayerProfile(uid)
	var medals := []
	var rm: Dictionary = RoomModule._dictOf(profile, "rankingMedal")
	var ids := rm.keys().map(func(k): return int(k))
	ids.sort()
	ids.reverse()
	for id in ids:
		medals.append({"id": id, "amount": rm.get(id, rm.get(str(id), 0))})
	setMedals(medals)
	setSkins(profile.get("permanentSkins", []))
	setVip(int(info.get("vipBitmap", 0)))
	setReborn(int(info.get("regeneratesCount", 0)))
	_id = uid
	setGuild(int(info.get("guildId", -1)), int(info.get("guildBadge", 0)), str(info.get("guildName", "")), uid,
		int(info.get("guildMedal", -1)), int(info.get("guildMedalId", -1111)))
	_layoutDynamicFrames()


func setReborn(level: int) -> void:
	var base: Control = ui("_imgBaseReborn")
	if _imgRank:
		_imgRank.queue_free()
	var lb: Label = ui("_txtReborn")
	lb.text = RebornUtils.getRebornName(level, true) if level > 0 else Localization.text("txt_no_reborn")
	_imgRank = RebornArmorial.new(level, RebornArmorial.TYPE_MINI)
	_imgRank.name = "_imgRank"
	_imgRank.scale = Vector2.ONE * 1.25
	base.add_child(_imgRank)
	_imgRank.position = Vector2(base.size.x * 0.5, base.size.y * (1 - 0.425))
	if level <= 0:
		_imgRank.modulate = Color(0.55, 0.55, 0.55)  # setAllChildGrayScaleEnabled


func setVip(bitmap: int) -> void:
	for ic in _vipIcons:
		ic.queue_free()
	_vipIcons = []
	for type in VIP_ICONS:
		var anchor := ui("_vip%d" % type) as Control
		if anchor == null:
			continue
		var icon := Sprite2D.new()
		icon.name = "icon"
		icon.texture = ResMgr.getFrame(VIP_ICONS[type])
		icon.scale = Vector2.ONE * 0.7
		var owned: bool = (VIP_BITMAP[type] & bitmap) != 0
		if not owned:
			GameUtils.setGrayScaleEnabled(icon, true)
		anchor.add_child(icon)
		_vipIcons.append(icon)
		# _addVipHint: the pack name, owned or not
		var hit := _hitBox(anchor, icon.texture.get_size() * icon.scale if icon.texture else Vector2(40, 40))
		_vipIcons.append(hit)
		var descKey := "txt_profile_desc_vip_owned" if owned else "txt_profile_desc_vip_locked"
		_onTap(hit, func(): _showTextHint(hit, Localization.text(VIP_NAME_KEYS.get(type, "")), Localization.text(descKey)))


## setGuild(guildId, guildBadge, guildName, userId, guildMedal, guildMedalId): the badge, the league medal (the worn
## medal item's icon first), the name (grey pictures without a guild); join for a guild while I have none, invite for
## a player without one when I can add members
func setGuild(guildId: int, guildBadge: int, guildName: String, userId: int = -1, guildMedal: int = -1,
		guildMedalId: int = -1111) -> void:
	_guildId = guildId
	_guildName = guildName
	_guildMedal = guildMedal
	var gm := GuildManager.getInstance()
	var medalConfig = ItemsManager.getInstance().getItemConfig(guildMedalId)
	var playerHasGuild := guildId > 0
	var meHasGuild := gm.hasGuild()
	var meInGuild := gm.getMeInMyGuild()
	var imgGuildMedal: String = medalConfig.getIcon() if medalConfig else GuildUtils.getGuildMedalFile(guildMedal)
	if hasUi("_imgGuildRank"):
		Utility.reloadImageTexture(ui("_imgGuildRank"), imgGuildMedal)
	if hasUi("_imgGuildBadge"):
		Utility.reloadImageTexture(ui("_imgGuildBadge"), GuildUtils.getGuildBadgeFile(guildBadge))
	var lb: Label = ui("_txtGuild")
	Utility._settings(lb).font_size = 18
	lb.text = guildName if playerHasGuild else Localization.text("txt_no_guild")
	TextUtils.fitTextWidth(lb, 160)
	for n in ["_imgGuildBadge", "_imgGuildRank"]:
		if hasUi(n):
			GameUtils.setGrayScaleEnabled(ui(n), not playerHasGuild)
	var btnJoin: BaseButton = ui("_btnJoinGuild") as BaseButton if hasUi("_btnJoinGuild") else null
	var btnInvite: BaseButton = ui("_btnInviteGuild") as BaseButton if hasUi("_btnInviteGuild") else null
	if btnJoin == null or btnInvite == null:
		return
	if playerHasGuild:
		var wasSentRequest := GuildManager.REQUESTED_JOIN_GUILD.has(guildId)
		btnJoin.visible = not meHasGuild
		btnJoin.disabled = not (gm.isUnlockFeature() and not wasSentRequest)
		btnInvite.visible = false
	else:
		var wasInvited := GuildManager.INVITED_USER.has(userId)
		var canInviteUser := meHasGuild and meInGuild != null and meInGuild.canRemoveMember()
		btnJoin.visible = false
		btnInvite.visible = canInviteUser
		btnInvite.disabled = wasInvited


func getGuildId() -> int:
	return _guildId


func _onBtnJoinGuildClicked() -> void:
	(ui("_btnJoinGuild") as BaseButton).disabled = true
	GuildManager.getInstance().getNetwork().sendGuildJoinRequest(_guildId, GuildConstants.JOIN_ACTION.JOIN)


func _onBtnInviteGuildClicked() -> void:
	(ui("_btnInviteGuild") as BaseButton).disabled = true
	if _id < 0:  # a bot
		GuildManager.notifyBot(Localization.text("txt_invite_user_successfully"))
		return
	GuildManager.getInstance().getNetwork().sendGuildInviteUserRequest(_id)


## setSkins: the permanent skins as inventory cells (4 a row, centred); no skin = no frame. setInfo comes again
## for the same user (profile response, VIP bought...): the same list is not rebuilt (the heaviest part of the tab)
func setSkins(skinIds: Array) -> void:
	var ids := skinIds.map(func(id): return int(id))
	if not _resetCellPool(_skinPool, ids, func(id): return id):
		return
	var n := ids.size()
	_imgFrameSkin.visible = n > 0
	if n <= 0:
		return
	(ui("_txtSkin") as Label).text = Localization.text("txt_profile_costume")
	_imgFrameSkin.size.x = _scrollView.size.x - MEDAL_FRAME_MARGIN_X * 2
	var nCol := 4
	var nRow := maxi(ceili(n / float(nCol)), 1)
	_imgFrameSkin.size.y = SKIN_BODY_MARGIN_TOP + SKIN_BODY_MARGIN_BOTTOM + nRow * SKIN_CELL_DY
	# the title tab + line keep their distance to the frame top (not scaled with the body)
	_applyTopChild(ui("_imgFrameSkinTitle"), _skinFrameDesignH)
	_applyTopChild(ui("_imgLine1"), _skinFrameDesignH)
	# the grid is known before the cells: the frame / scroll get their size now, the cells fill in frame by frame
	var nColActual := mini(n, nCol)
	_fillCellPool(_skinPool, {"nCol": nCol, "dx": SKIN_CELL_DX, "dy": SKIN_CELL_DY,
		"bx": _imgFrameSkin.size.x * 0.5 - (nColActual - 1) * SKIN_CELL_DX * 0.5,
		"by": SKIN_BODY_MARGIN_TOP + SKIN_CELL_DY * 0.5})


## _createSkinCell: one inventory cell; no equip / trial from here: the item hint of the skin it holds now
## (the id is read at the tap, the cell is reused)
func _createSkinCell() -> Control:
	var cell := InventoryItemUI.new()
	cell.scale = Vector2.ONE * SKIN_CELL_SCALE
	cell.name = "skin"
	if cell.hasUi("_btnItem"):
		(cell.ui("_btnItem") as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hit := _hitBox(cell, InventoryItemUI.SIZE)
	_onTap(hit, func(): _showItemHint(cell, cell.getId()))
	return cell


## _applySkinCell: the skin of the cell (amount > 0: not the grey "not available"); setInfo shows the amount /
## expiry / red-dot badges again, so they are hidden after each apply
func _applySkinCell(cell: Control, itemId: int) -> void:
	cell.setInfo(ItemData.create(itemId, 1, -1))
	for n in ["_frameAmount", "_frameExp", "_frameNotAvailable", "_txtATT", "_imgCheck", "_btnAdd", "_imgReddot",
			"_imgTagNew"]:
		if cell.hasUi(n):
			(cell.ui(n) as CanvasItem).visible = false


## setMedals: the ranking medals (item icon + amount), 5 a row from the left; none = no frame
func setMedals(medals: Array) -> void:
	if not _resetCellPool(_medalPool, medals, func(m): return "%d:%s" % [int(m["id"]), str(m["amount"])]):
		return
	var n := medals.size()
	_imgFrameMedal.visible = n > 0
	if n <= 0:
		return
	_imgFrameMedal.size.x = _scrollView.size.x - MEDAL_FRAME_MARGIN_X * 2
	var nCol := 5
	var nRow := maxi(ceili(n / float(nCol)), 1)
	var dx := 85.0
	var dy := 80.0
	_imgFrameMedal.size.y = 50 + 20 + nRow * dy
	_applyTopChild(ui("_txtMedal"), _medalFrameDesignH)
	_applyTopChild(ui("_imgLine2"), _medalFrameDesignH)
	_fillCellPool(_medalPool, {"nCol": nCol, "dx": dx, "dy": dy, "bx": GRID_LEFT_PAD + dx * 0.5, "by": 50 + dy * 0.5})


## _createMedalCell: the medal icon + "xN"; the hint reads the medal it holds at the tap (the cell is reused)
func _createMedalCell() -> Control:
	var w := Control.new()
	w.name = "medal"
	w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := Sprite2D.new()
	s.name = "icon"
	w.add_child(s)
	var lb := Utility.createText("", 20)
	lb.name = "amount"
	Utility.setOutline(lb, Color.BLACK, 2)
	w.add_child(lb)
	lb.position = Vector2(10, 12)
	var hit := _hitBox(w, Vector2(64, 64))
	_onTap(hit, func():
		var info := _getMedalInfo(int(w.get_meta(&"medalId", 0)))
		_showTextHint(hit, info["name"], info["desc"]))
	return w


func _applyMedalCell(w: Control, d: Dictionary) -> void:
	var id := int(d["id"])
	w.set_meta(&"medalId", id)
	var s := w.get_node("icon") as Sprite2D
	var tex := ResMgr.getFrame(ItemUtils.getItemImage(id))
	s.texture = tex
	if tex:
		s.scale = Vector2.ONE * minf(64 / tex.get_size().x, 64 / tex.get_size().y)
	(w.get_node("amount") as Label).text = "x" + MeowUtils.formatNumber(float(d["amount"]), 5, true)


# ──────────────────────── the reused cell grid (_createCellPool) ────────────────────────

## _createCellPool(parent, create, apply, newPerFrame): the cells of one frame (medals / skins), made once by
## create() and kept in cells; new data only apply(cell, item) again. At most newPerFrame new cells a frame.
## keys: the data keys of the last set (the same set is skipped); null = never set (the CCS frame still has its
## design size, so the first [] is handled too)
func _createCellPool(parent: Control, create: Callable, apply: Callable, newPerFrame: int) -> Dictionary:
	return {"parent": parent, "create": create, "apply": apply, "newPerFrame": newPerFrame, "cells": [],
		"keys": null, "items": [], "index": 0, "grid": {}}


## _resetCellPool(pool, items, keyOf): false = the same data as last time, nothing to rebuild
func _resetCellPool(pool: Dictionary, items: Array, keyOf: Callable) -> bool:
	var keys := items.map(keyOf)
	if pool["keys"] != null and keys == pool["keys"]:
		return false
	pool["keys"] = keys
	pool["items"] = items
	pool["index"] = 0
	for cell in pool["cells"]:
		cell.visible = false
	return true


## _fillCellPool(pool, grid): the first chunk now (the visible part is not empty), the rest in the next frames
func _fillCellPool(pool: Dictionary, grid: Dictionary) -> void:
	pool["grid"] = grid
	_buildCellPoolStep(pool)
	set_process(_hasPendingCells())


func _buildCellPoolStep(pool: Dictionary) -> void:
	var grid: Dictionary = pool["grid"]
	var cells: Array = pool["cells"]
	var items: Array = pool["items"]
	var nCol := int(grid["nCol"])
	var created := 0
	while int(pool["index"]) < items.size():
		var i := int(pool["index"])
		var cell: Control = cells[i] if i < cells.size() else null
		if cell == null:
			if created >= int(pool["newPerFrame"]):
				break
			cell = pool["create"].call()
			cells.append(cell)
			(pool["parent"] as Control).add_child(cell)
			_passMouse(cell)
			created += 1
		pool["apply"].call(cell, items[i])
		cell.position = Vector2(float(grid["bx"]) + float(grid["dx"]) * (i % nCol),
			float(grid["by"]) + float(grid["dy"]) * (i / nCol))
		cell.visible = true
		pool["index"] = i + 1


func _hasPendingCells() -> bool:
	for pool in [_medalPool, _skinPool]:
		if int(pool["index"]) < (pool["items"] as Array).size():
			return true
	return false


## schedule(pool.step, 0): the next chunk of new cells each frame until both grids are full
func _process(_dt: float) -> void:
	for pool in [_medalPool, _skinPool]:
		if int(pool["index"]) < (pool["items"] as Array).size():
			_buildCellPoolStep(pool)
	if not _hasPendingCells():
		set_process(false)


func getSkinCount() -> int: return (_skinPool["items"] as Array).size()
func getMedalCount() -> int: return (_medalPool["items"] as Array).size()


## the visible frames stack under the reborn / VIP / guild bases; the scroll content fits them
func _layoutDynamicFrames() -> void:
	var top := _imgBaseRebornGuild.position.y + _imgBaseRebornGuild.size.y
	for f in [_imgFrameSkin, _imgFrameMedal]:
		if not f.visible:
			continue
		top += MEDAL_FRAME_GAP_Y
		top += _frameTopOverhang(f)  # the title tab / line above the frame
		f.set_anchors_preset(Control.PRESET_TOP_LEFT)
		f.position = Vector2((_pnl.size.x - f.size.x) * 0.5, top)
		top += f.size.y
	_content.custom_minimum_size = Vector2(_scrollView.size.x, maxf(top + SCROLL_BOTTOM_PADDING, _scrollView.size.y))
	_content.size = _content.custom_minimum_size
	# the panel's design anchors stretch: pin them top-left first (same rect), a size on stretched anchors warns
	# ("overridden after _ready") each time the reused popup comes back into the tree
	if _pnl.anchor_left != _pnl.anchor_right or _pnl.anchor_top != _pnl.anchor_bottom:
		_pnl.set_anchors_preset(Control.PRESET_TOP_LEFT, false)
	_pnl.size = _content.size


## _applyTopChild(node, designH): x stays on its anchor (centred), y keeps the design distance to the frame top
## (anchors y -> 0, offsets from the design height)
static func _applyTopChild(node: Control, designH: float) -> void:
	if node == null:
		return
	var h := node.offset_bottom - node.offset_top + (node.anchor_bottom - node.anchor_top) * designH
	var top := node.anchor_top * designH + node.offset_top
	node.anchor_top = 0
	node.anchor_bottom = 0
	node.offset_top = top
	node.offset_bottom = top + h


## _frameTopOverhang: how far the decoration children (title tab, line) stick out above the frame top
func _frameTopOverhang(frame: Control) -> float:
	var children := []
	if frame == _imgFrameSkin:
		children = [ui("_imgFrameSkinTitle"), ui("_imgLine1")]
	elif frame == _imgFrameMedal:
		children = [ui("_imgLine2")]
	var over := 0.0
	for c in children:
		var ctl := c as Control
		if ctl == null or not ctl.visible:
			continue
		over = maxf(over, -(ctl.anchor_top * frame.size.y + ctl.offset_top))
	return over


# ──────────────────────── Hints (InteractPopup.showTextHintAtNode / showItemHintAtNode) ────────────────────────

## VipConstants.TYPE -> the VIP title keys (VIP Vàng / Bạch Kim / Kim Cương)
const VIP_NAME_KEYS := {1: "txt_personal_record_title_21", 2: "txt_personal_record_title_22", 3: "txt_personal_record_title_23"}
## RankingNewModule.getGroupName(group)
const RANK_GROUP_NAMES := {0: "fish_name_1", 1: "fish_name_2", 2: "fish_name_3", 3: "fish_name_9", 4: "fish_name_10",
	5: "fish_name_14", 6: "fish_name_19", 7: "fish_name_18", 8: "txt_ranking_8", 9: "txt_ranking_9", 10: "txt_ranking_10"}

var _hintDelegate = null


func setHintDelegate(d) -> void:
	_hintDelegate = d


## a transparent touch box of size sz centred on node's origin (Sprite2D-like children) or covering a Control
func _hitBox(node: Node, sz: Vector2) -> Control:
	var hit := Control.new()
	hit.name = "hintHit"
	hit.mouse_filter = Control.MOUSE_FILTER_STOP
	hit.size = sz
	if node is Control and (node as Control).size != Vector2.ZERO and node.get_class() != "Control":
		hit.size = (node as Control).size
	else:
		hit.position = -sz * 0.5
	node.add_child(hit)
	return hit


## a tap on `c` (released without moving past TAP_SLOP from its press, if it saw one); the press goes on to the list
## (a drag scrolls)
func _onTap(c: Control, f: Callable) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	var press := [Vector2.INF]
	c.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
			press[0] = e.global_position
		elif InteractPopup._isClick(e):
			var moved: float = 0.0 if press[0] == Vector2.INF else e.global_position.distance_to(press[0])
			press[0] = Vector2.INF
			if moved <= TAP_SLOP:
				c.accept_event()
				f.call())


## a cell made after the content went into the list: its controls that stop the mouse let it on to the list
## (ScrollList does it for the content it was given); buttons keep theirs
static func _passMouse(node: Node) -> void:
	if node is Control and not node is BaseButton and (node as Control).mouse_filter == Control.MOUSE_FILTER_STOP:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_PASS
	for c in node.get_children():
		_passMouse(c)


## _addDynamicTextHint(widget, nameKey, descFn): the description is computed at the tap (it follows the user shown)
func _addTextHint(widget: Control, nameKey: String, descFn: Callable) -> void:
	if widget == null:
		return
	_onTap(widget, func(): _showTextHint(widget, Localization.text(nameKey), descFn.call()))


func _showTextHint(node: Node, n: String, desc: String) -> void:
	if _hintDelegate:
		_hintDelegate.showTextHintAtNode(node, n, desc)


func _showItemHint(node: Node, itemId: int) -> void:
	if _hintDelegate:
		_hintDelegate.showItemHintAtNode(node, itemId)


## no guild: "txt_no_guild"; else the league tier of the guild (guildMedal 1..7)
func _getGuildDesc() -> String:
	if _info == null or int(_info.get("guildId", 0)) <= 0:
		return Localization.text("txt_no_guild")
	var tier := clampi(int(_info.get("guildMedal", 1)), 1, 7)
	return Localization.text("txt_profile_guild_league_rank") + ": " + Localization.text("txt_guild_tier_%d" % tier)


## _getMedalInfo(itemId): "Huy chương BXH" + "<group>: Top <rank>" read from the icon Rank_<group>_<rank>.png
func _getMedalInfo(itemId: int) -> Dictionary:
	var title := Localization.text("txt_profile_medal_title")
	var re := RegEx.create_from_string("^Rank_(\\d+)_(\\d+)\\.png$")
	var m := re.search(ItemUtils.getItemImage(itemId))
	if m == null:
		return {"name": title, "desc": ""}
	var group := m.get_string(1).to_int()
	var rank := m.get_string(2).to_int() + 1
	var groupName := Localization.text(RANK_GROUP_NAMES[group]) if RANK_GROUP_NAMES.has(group) else str(group)
	return {"name": title, "desc": Localization.text("txt_profile_medal_desc").replace("{name}", groupName).replace("{rank}", str(rank))}
