## InteractProfileTab — src/game/room/ui/interact/InteractProfileTab.js (layout _ccs.InteractProfileTab): the
## profile of the selected player in the interact popup, scrolling: reborn badge + name, the 3 VIP icons (grey when
## not owned), the guild ("no guild" until the guild module), the permanent gun skins (INGAME_PROFILE_INFO
## permanentSkins, 4 a row) and the ranking medals (5 a row). Frames without content are hidden and the frames stack
## under the top bases (_layoutDynamicFrames).
## TODO(GĐ2): guild info / join / invite (GuildManager), VIP data of my own purchases, secret skin order
class_name InteractProfileTab
extends BaseNode

const CCS := "res://scenes/ccs/game/freemode/interact/InteractProfileTab.tscn"
const MEDAL_FRAME_MARGIN_X := 14.0
const MEDAL_FRAME_GAP_Y := 10.0
const GRID_LEFT_PAD := 24.0
const SCROLL_BOTTOM_PADDING := 24.0
const SKIN_CELL_SCALE := 0.72
const SKIN_CELL_DX := 110.0
const SKIN_CELL_DY := 150.0
const SKIN_BODY_MARGIN_TOP := 40.0
const SKIN_BODY_MARGIN_BOTTOM := 24.0
const VIP_ICONS := {1: "icon_vip_gold_small.png", 2: "icon_vip_platinum_small.png", 3: "icon_vip_diamond_small.png"}
const VIP_BITMAP := {1: 1, 2: 2, 3: 4}  # VipConstants.TYPE -> VIP_BITMAP

var _scrollView: ScrollContainer
var _content: Control
var _pnl: Control
var _imgBaseRebornGuild: Control
var _imgFrameSkin: Control
var _imgFrameMedal: Control
var _info = null
var _imgRank: Node = null
var _vipIcons: Array = []
var _skins: Array = []
var _medals: Array = []
var _skinFrameDesignH := 0.0
var _medalFrameDesignH := 0.0


func _init() -> void:
	super()
	name = "_profileTab"
	syncAllChild(CCS)
	_scrollView = ui("_scrollView")
	_scrollView.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_content = ui("_scrollView_Content")
	_pnl = ui("_pnl")
	_imgBaseRebornGuild = ui("_imgBaseRebornGuild")
	_imgFrameSkin = ui("_imgFrameSkin")
	_imgFrameMedal = ui("_imgFrameMedal")
	_skinFrameDesignH = _imgFrameSkin.offset_bottom - _imgFrameSkin.offset_top
	_medalFrameDesignH = _imgFrameMedal.offset_bottom - _imgFrameMedal.offset_top
	for n in ["_btnJoinGuild", "_btnInviteGuild"]:
		if hasUi(n):
			(ui(n) as CanvasItem).visible = false
	_addTextHint(ui("_imgBaseReborn"), "txt_reborn", func(): return Localization.text("txt_profile_desc_reborn"))
	_addTextHint(ui("_imgBaseGuild"), "txt_guild", _getGuildDesc)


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
	setGuild(int(info.get("guildId", 0)), str(info.get("guildName", "")))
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


func setGuild(guildId: int, guildName: String) -> void:
	var lb: Label = ui("_txtGuild")
	lb.text = guildName if guildId > 0 else Localization.text("txt_no_guild")
	for n in ["_imgGuildBadge", "_imgGuildRank"]:
		if hasUi(n):
			(ui(n) as CanvasItem).modulate = Color.WHITE if guildId > 0 else Color(0.55, 0.55, 0.55)


## setSkins: the permanent skins as inventory cells (4 a row, centred); no skin = no frame
func setSkins(skinIds: Array) -> void:
	for c in _skins:
		c.queue_free()
	_skins = []
	for id in skinIds:
		var cell := InventoryItemUI.new()
		cell.setInfo(ItemData.create(int(id), 1, -1))
		cell.scale = Vector2.ONE * SKIN_CELL_SCALE
		cell.name = "skin"
		_imgFrameSkin.add_child(cell)
		_skins.append(cell)
		# no equip / trial from here: the item hint instead (cell.onClicked replaced)
		if cell.hasUi("_btnItem"):
			(cell.ui("_btnItem") as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		var skinId := int(id)
		var hit := _hitBox(cell, InventoryItemUI.SIZE)
		_onTap(hit, func(): _showItemHint(cell, skinId))
	var n := _skins.size()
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
	var nColActual := mini(n, nCol)
	var bx := _imgFrameSkin.size.x * 0.5 - (nColActual - 1) * SKIN_CELL_DX * 0.5
	for i in n:
		_skins[i].position = Vector2(bx + SKIN_CELL_DX * (i % nCol), SKIN_BODY_MARGIN_TOP + SKIN_CELL_DY * (0.5 + i / nCol))


## setMedals: the ranking medals (item icon + amount), 5 a row from the left; none = no frame
func setMedals(medals: Array) -> void:
	for m in _medals:
		m.queue_free()
	_medals = []
	for d in medals:
		var w := Control.new()
		w.name = "medal"
		w.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tex := ResMgr.getFrame(ItemUtils.getItemImage(int(d["id"])))
		if tex:
			var s := Sprite2D.new()
			s.texture = tex
			var f := minf(64 / tex.get_size().x, 64 / tex.get_size().y)
			s.scale = Vector2.ONE * f
			w.add_child(s)
		var lb := Utility.createText("x" + MeowUtils.formatNumber(float(d["amount"]), 5, true), 20)
		Utility.setOutline(lb, Color.BLACK, 2)
		w.add_child(lb)
		lb.position = Vector2(10, 12)
		_imgFrameMedal.add_child(w)
		_medals.append(w)
		var medalId := int(d["id"])
		var hit := _hitBox(w, Vector2(64, 64))
		_onTap(hit, func():
			var info := _getMedalInfo(medalId)
			_showTextHint(hit, info["name"], info["desc"]))
	var n := _medals.size()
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
	for i in n:
		_medals[i].position = Vector2(GRID_LEFT_PAD + dx * (0.5 + i % nCol), 50 + dy * (0.5 + i / nCol))


func getSkinCount() -> int: return _skins.size()
func getMedalCount() -> int: return _medals.size()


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


func _onTap(c: Control, f: Callable) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.gui_input.connect(func(e):
		if InteractPopup._isClick(e):
			c.accept_event()
			f.call())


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
