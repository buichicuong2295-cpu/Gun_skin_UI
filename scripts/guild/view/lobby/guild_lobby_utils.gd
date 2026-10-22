## GuildLobbyUtils — helpers of the guild lobby / detail / user detail / mail views (no JS counterpart: the Cocos
## widget helpers they use: UIUtils.setContainer, Utility.getWorldPosition, meow.cc.fixTextWidth, ck.Text.setNumber,
## and calls into guild views of other groups found at runtime, so these views compile while those are stubs).
class_name GuildLobbyUtils
extends RefCounted

## the "folder/frame.png" frames the _ccs ctors (src/game/_ccs/guild/lobby.js, info.js) set with
## UIUtils.setImageTexture / loadButtonTextures: the converted layouts carry none of them (applyTextures sets them)
const TEXTURES := {
	"GuildLobby": [
		["_imgBgr", "dynamic-update/guild_bgr_3.png"],
		["_btnMainContribute", "guild-lobby/Button_cong_hien.png"],
		["_imgTitleBgr", "guild-lobby/Title_Background.png"],
	],
	"GuildLobbyButton": [
		["_imgLabel", "guild-lobby/Building_Label_Background.png"],
	],
	"GuildWeeklyContributeWidget": [
		["_imgBgr", "guild-weekly-contribute/frame_info.png"],
		["_imgClock", "guild-quest/clock.png"],
		["__imgBg", "guild-contribute/frame_XP_progress_2.png"],
		["_imgProgress", "guild-contribute/frame_XP_progress_3.png"],
		["_imgXpIcon", "guild-info/icon_XP.png"],
		["_imgDontShowAgainBox", "guild-lobby/box_checkbox.png"],
		["_imgDontShowAgainCheck", "guild-lobby/check_in_checkbox.png"],
	],
	"GuildWeeklyContributeWidgetBig": [
		["_imgBgr", "guild-weekly-contribute/banner_on_screen.png"],
		["_imgClock", "guild-quest/clock.png"],
		["__imgBg", "guild-contribute/frame_XP_progress_2.png"],
		["_imgProgress", "guild-contribute/frame_XP_progress_3.png"],
		["_imgXpIcon", "guild-info/icon_XP.png"],
	],
	"GuildWeeklyMemberContributeMilestone": [
		["_imgMilestone", "guild-weekly-contribute/slot_rank.png"],
		["__imgBg", "guild-info/frame_diemconghien_2.png"],
		["_imgContributePoint", "guild-info/icon_XP.png"],
	],
	"GuildWeeklyMemberContributePopup": [
		["_imgPopup", "guild-weekly-contribute/banner_rank.png"],
	],
	"GuildWarningWeeklyContributePopup": [
		["_imgPopup", "guild-weekly-contribute/banner_muc_tieu.png"],
		["__imgBg", "guild-contribute/frame_XP_progress_2.png"],
		["_imgProgress", "guild-contribute/frame_XP_progress_3.png"],
		["_imgXpIcon", "guild-info/icon_XP.png"],
		["_imgBtnContribute", "guild-contribute/btn_yellow.png"],
	],
	"GuildFailWeeklyContributePopup": [
		["_imgNoc", "guild-weekly-contribute/Noc_lose.png"],
		["_imgPopup", "guild-weekly-contribute/banner_muc_tieu.png"],
		["__imgBg", "guild-contribute/frame_XP_progress_2.png"],
		["_imgProgress", "guild-contribute/frame_XP_progress_3.png"],
		["_imgXpIcon", "guild-info/icon_XP.png"],
		["_btnQuickJoin", "guild-lobby/btn_vao_lang.png"],
	],
	"GuildMemberMilestone": [
		["_imgMilestone", "guild-detail/slot_rank_wood.png"],
		["__imgBg", "guild-info/frame_diemconghien_2.png"],
		["_imgContributePoint", "guild-info/icon_XP.png"],
		["__imgBgWeek", "guild-info/frame_diemconghien_2.png"],
	],
	"GuildMineDetailPopup": [
		["_imgPopup", "dynamic-update/guild_bgr_1.png"],
		["_imgInfoBgr", "guild-detail/popup_infor_user.png"],
		["_imgLine", "guild-info/line.png"],
		["_imgBtnContribute", "guild-contribute/btn_yellow.png"],
		["_imgEditInfo", "guild-info/icon_edit.png"],
		["_imgSearch", "guild-info/icon_search.png"],
		["__imgBg", "guild-detail/popup_wood_rank_infor.png"],
		["_imgTotalXP", "guild-info/icon_XP.png"],
		["_btnCopyGuildID", "guild-info/icon_copy.png"],
		["_btnLeave", "guild-info/btn_red.png"],
		["_btnEditInfo", "guild-info/btn_blue.png"],
		["_btnSearch", "guild-info/btn_blue.png"],
	],
	"GuildOtherDetailPopup": [
		["_imgPopup", "dynamic-update/guild_bgr_1.png"],
		["_imgInfoBgr", "guild-detail/popup_infor_user.png"],
		["_imgLine", "guild-info/line.png"],
		["__imgBg", "guild-detail/popup_wood_rank_infor.png"],
		["_imgTotalXP", "guild-info/icon_XP.png"],
		["_btnCopyGuildID", "guild-info/icon_copy.png"],
	],
}


## the k-th node named N of the layout (nested layouts excluded) gets the k-th frame listed for N (a button: all its
## states); a node the converter hid for want of a texture (self_modulate alpha 0) shows again
static func applyTextures(node: BaseNode, layout: String) -> void:
	var pairs: Array = TEXTURES.get(layout, [])
	var root := node.getRootNode()
	if pairs.is_empty() or root == null:
		return
	var byName := {}
	for c in root.find_children("*", "", true, false):
		if c.owner != root and c.owner != null:
			continue  # a nested layout's node
		var nm := String(c.name)
		if not byName.has(nm):
			byName[nm] = []
		byName[nm].append(c)
	var used := {}
	for p in pairs:
		var list: Array = byName.get(p[0], [])
		var k: int = used.get(p[0], 0)
		used[p[0]] = k + 1
		var tex := ResMgr.getTexture(p[1])
		if k >= list.size() or tex == null:
			continue
		var n: Node = list[k]
		if n is CanvasItem:
			(n as CanvasItem).self_modulate.a = 1
		if n is BaseButton:
			UIUtils.loadButtonTextures(n as Control, p[1], p[1], p[1])
		elif n is TextureRect:
			(n as TextureRect).texture = tex
		elif n is NinePatchRect:
			(n as NinePatchRect).texture = tex


## UIUtils.setContainer(widget, container): the widget takes the container's size, the container (and the layout
## root) sit at the widget's top-left; the widget's origin stays the container's anchor point (pivot)
static func setContainer(w: Control, container: Control) -> void:
	var sz := container.size
	var pivot := container.pivot_offset
	container.set_anchors_preset(Control.PRESET_TOP_LEFT)
	container.position = Vector2.ZERO
	container.size = sz
	w.size = sz
	w.custom_minimum_size = sz
	w.pivot_offset = pivot
	var root := (w as BaseNode).getRootNode() if w is BaseNode else null
	if root and root != container:
		root.set_anchors_preset(Control.PRESET_TOP_LEFT)
		root.position = Vector2.ZERO
		root.size = sz


## Utility.getWorldPosition(node) seen from `target`: the node's centre in target's local coordinates
static func centerIn(node: Control, target: CanvasItem) -> Vector2:
	var g := node.get_global_transform_with_canvas() * (node.size * 0.5)
	return target.get_global_transform_with_canvas().affine_inverse() * g


## the single-line width of a label's text (Cocos Text content size)
static func textWidth(l: Label) -> float:
	if not is_instance_valid(l):
		return 0.0
	var s := l.label_settings
	var font: Font = s.font if s and s.font else l.get_theme_font(&"font")
	var fs: int = s.font_size if s else l.get_theme_font_size(&"font_size")
	return font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x if font else 0.0


## label.setString on a Label or a rich label (HtmlText / CustomRichText)
static func setText(n: Node, s: String) -> void:
	if not is_instance_valid(n):
		return
	if n.has_method(&"setString"):
		n.call(&"setString", s)
	elif n is Label:
		(n as Label).text = s


## ck.Text.setNumber(n): StrUtils.formatNumber (13 characters)
static func setNumber(n: Node, value: float) -> void:
	setText(n, GuildUtils.formatNumber(value))


## txt.enableShadow(color, cc.size(1, -1), 0)
static func setShadow(l: Label, color: Color) -> void:
	if not is_instance_valid(l):
		return
	var s := Utility._settings(l)
	s.shadow_color = color
	s.shadow_offset = Vector2(1, 1)
	s.shadow_size = 0


## a sprite frame on an image node, its size unchanged (UIUtils.setImageTexture)
static func setImage(n: Control, frame: String) -> void:
	UIUtils.loadTexture(n, frame)


## the guild view `className` (a class_name of another group's port) or null when it is not ported yet
static func viewClass(className: String) -> Script:
	return NotifyUtil.globalClass(className)


## ClassName.method(args...) of a guild view of another group; extra args are dropped when the (stub) method takes
## fewer; null when the class or the method does not exist
static func callStatic(className: String, method: String, args: Array = []) -> Variant:
	var cls := viewClass(className)
	if cls == null:
		return null
	for m in cls.get_script_method_list():
		if m.get("name") == method:
			var n: int = (m.get("args", []) as Array).size()
			return cls.callv(method, args.slice(0, n))
	return null


## ClassName.CONST[key] of a guild view of another group, or `fallback`
static func classConst(className: String, constName: String, key: String, fallback: Variant) -> Variant:
	var cls := viewClass(className)
	if cls == null:
		return fallback
	var c = cls.get_script_constant_map().get(constName)
	if c is Dictionary:
		return (c as Dictionary).get(key, fallback)
	return fallback


## obj.method(args...) when the object has it
static func callIf(obj: Object, method: StringName, args: Array = []) -> Variant:
	if obj != null and is_instance_valid(obj) and obj.has_method(method):
		return obj.callv(method, args)
	return null


static func isValid(o) -> bool:
	return o != null and is_instance_valid(o) and (not (o is Node) or not (o as Node).is_queued_for_deletion())
