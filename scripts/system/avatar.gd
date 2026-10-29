## Avatar — ported core of src/game/system/logic/Avatar.js
## Circle (border ica_avatar.png, picture clipped to a circle) or square (avatar_frame_square.png, picture inside the
## 8 px border); default avatar until the URL picture is loaded (AsyncSprite, disk cache).
## The node's origin is the avatar centre (JS anchor 0.5): position it at the Cocos point, adaptWithSize scales it.
## Record avatars (custom_2_<id>) show personal_record_icon_<id>.png on avatar_bg.png.
## VIP HUD borders (Avatar_VIP_*_Round / _Square) play the VIP spine ("round" / "square") over the hidden border.
## HUD frames: a square avatar's picture sits inside the border minus its padding (setPadding); the HUD item frames
## (ItemHUDConfigData get*AvatarFrame: the item's hud.squareAvatar) come from getFriendAvatarFrame & co.
## TODO(GĐ2): user-id updates (AvatarModule), big avatar popup, facebook avatar.
class_name Avatar
extends Control

const AVATAR_TYPE_CIRCLE := 1
const AVATAR_TYPE_SQUARE := 2
const SQUARE_BORDER_THICKNESS := 8.0
const BoxSizing := {"BorderBox": 1, "ContentBox": 2, "NonBorder": 3}

const CircleClipShader := preload("res://shaders/circle_clip.gdshader")

var type := AVATAR_TYPE_CIRCLE
var borderName := ""
var url := ""
var userID := -1
var border: TextureRect
var defaultAvatar: TextureRect
var avatar: AsyncSprite
var _clipper: Control = null
var _boxSizing: int = BoxSizing.BorderBox
var _borderSize := Vector2.ZERO
var _holder: Control = null
var _defaultBg: TextureRect = null  # avatar_bg.png behind a record avatar
var _objectAvatar: TextureRect = null  # record avatar (custom_2_<id>)
var padding := {"top": 0.0, "right": 0.0, "bottom": 0.0, "left": 0.0}


static func create(p_url: String = "", p_type: int = AVATAR_TYPE_CIRCLE, p_border: String = "") -> Avatar:
	var a := Avatar.new()
	a.type = p_type
	a.borderName = p_border if p_border != "" else ("ica_avatar.png" if p_type == AVATAR_TYPE_CIRCLE else "avatar_frame_square.png")
	a._init_ui()
	a.updateAvatar(p_url)
	return a


func _init_ui() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	border = _image(borderName.trim_prefix("#"))
	_borderSize = border.size
	setPadding()
	var defTex := ResMgr.getTexture(Res.default_avatar)
	var inner: Vector2
	var shift := Vector2.ZERO  # the picture's centre off the border's (Godot y down)
	if type == AVATAR_TYPE_SQUARE:
		inner = _borderSize - Vector2.ONE * SQUARE_BORDER_THICKNESS 			- Vector2(padding["left"] + padding["right"], padding["top"] + padding["bottom"])
		shift = Vector2(padding["left"] - padding["right"], padding["top"] - padding["bottom"]) * 0.5
	else:
		inner = defTex.get_size() if defTex else _borderSize
	# picture holder: circle -> each picture clipped round by circle_clip.gdshader (cc.ClippingNode + drawSolidCircle;
	# not clip_children: a canvas group copies the back buffer every frame on GLES3)
	var holder: Control
	if type == AVATAR_TYPE_CIRCLE:
		_clipper = Control.new()
		_clipper.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_clipper.size = inner
		_clipper.position = -inner * 0.5
		add_child(_clipper)
		holder = _clipper
	else:
		holder = Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.size = inner
		holder.position = -inner * 0.5 + shift
		add_child(holder)
	_holder = holder
	_defaultBg = TextureRect.new()
	_defaultBg.texture = ResMgr.getTexture("avatar_bg.png")
	_defaultBg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_defaultBg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED  # UIUtils.scaleToFitFill
	_defaultBg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_defaultBg.size = inner
	_defaultBg.visible = false
	holder.add_child(_defaultBg)
	_clipCircle(_defaultBg)
	defaultAvatar = TextureRect.new()
	defaultAvatar.texture = defTex
	defaultAvatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	defaultAvatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED  # UIUtils.scaleToFitFill
	defaultAvatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	defaultAvatar.size = inner
	holder.add_child(defaultAvatar)
	_clipCircle(defaultAvatar)
	avatar = AsyncSprite.create(inner, onFinishLoad)
	avatar.visible = false
	holder.add_child(avatar)
	_clipCircle(avatar)
	add_child(border)  # border above the picture
	border.position = -_borderSize * 0.5
	_initSpineAvatar()


## setPadding: the HUD borders whose picture area is not the 8 px border (Avatar.js)
const PADDINGS := {
	"Avatar_BachKim.png": [4, 4, 16, 4], "Avatar_KimCuong.png": [6, 6, 18, 6], "Avatar_Vang.png": [6, 6, 9, 6],
	"Avatar_Bac.png": [5, 5, 5, 5], "Avatar_Dong.png": [5, 5, 5, 5], "BCUserAvatarFrameGolden.png": [0, 0, 19, 0],
	"hud_avatar_square_dragon.png": [13, 13, 13, 13], "Avatar_Fruit.png": [12, 12, 12, 12],
	"Avatar_Noel.png": [12, 12, 12, 12], "Avatar_Tet.png": [12, 12, 12, 12], "Avatar_Woman.png": [12, 16, 12, 12],
	"Avatar_Labour.png": [3, 5, 5, 6], "Avatar_VIP_Gold_Square.png": [6, 15, 8, 9],
	"Avatar_VIP_Platinum_Square.png": [6, 12, 8, 9], "Avatar_VIP_Diamond_Square.png": [6, 15, 8, 7],
	"Avatar_Royal_Square.png": [27, 22, 22, 22], "Avatar_MidAutumn.png": [4, 11, 14, 22],
	"Avatar_Halloween.png": [8, 8, 14, 11], "Avatar_Mitsuri.png": [14, 16, 14, 16], "Avatar_Xmas.png": [4, 4, 4, 4],
}  # [top, right, bottom, left]


func setPadding() -> void:
	var p: Array = PADDINGS.get(borderName.trim_prefix("#"), [0, 0, 0, 0])
	padding = {"top": float(p[0]), "right": float(p[1]), "bottom": float(p[2]), "left": float(p[3])}


## ItemHUDConfigData.getFriendAvatarFrame / getMinigameAvatarFrame / getMinigameOtherAvatarFrame /
## getEndlessBossAvatarFrame (setHudData: all the item's "squareAvatar"); "" when the id is no HUD item
static func getFriendAvatarFrame(p_hudId: int) -> String:
	if p_hudId <= 0 or p_hudId == ItemConstants.ITEM_ID.UNKNOWN:
		return ""
	var cfg := ItemsManager.getInstance().getItemConfig(p_hudId)
	if cfg == null:
		return ""
	var hud = cfg.data.get("hud")
	return str(hud.get("squareAvatar", "")) if hud is Dictionary else ""


static func getMinigameAvatarFrame(p_hudId: int) -> String:
	return getFriendAvatarFrame(p_hudId)


static func getMinigameOtherAvatarFrame(p_hudId: int) -> String:
	return getFriendAvatarFrame(p_hudId)


static func getEndlessBossAvatarFrame(p_hudId: int) -> String:
	return getFriendAvatarFrame(p_hudId)


func _image(frame: String) -> TextureRect:
	var img := TextureRect.new()
	img.texture = ResMgr.getTexture(frame)
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if img.texture:
		img.size = img.texture.get_size()
	return img


## a picture in the circle holder (positioned in it, not scaled): the holder's inscribed ellipse in its local space
func _clipCircle(item: Control) -> void:
	if _clipper == null:
		return
	var m := ShaderMaterial.new()
	m.shader = CircleClipShader
	m.set_shader_parameter(&"center", _clipper.size * 0.5 - item.position)
	m.set_shader_parameter(&"radius", _clipper.size * 0.5)
	item.material = m


func updateAvatar(p_url: String) -> void:
	url = p_url if p_url != null else ""
	_setRecordAvatar(-1)
	if url.contains("custom"):
		# Avatar.parseCustomAvatarData: custom_<type>_<id>; type 2 = RECORD (PersonalRecordIcon.createAvatarImage)
		var parts := url.split("_")
		var avatarType := parts[1].to_int() if parts.size() > 1 else 1
		var avatarId := parts[2].to_int() if parts.size() > 2 else 0
		if avatarType == TYPE_RECORD:
			avatar.updatePath("")  # cancels the previous user's picture still loading
			_setRecordAvatar(avatarId)
			return
	# the default avatar until the new picture is loaded (a memory cache hit shows it at once via onFinishLoad)
	defaultAvatar.visible = true
	avatar.visible = false
	if url == "" or url.contains("custom"):
		avatar.updatePath("")  # cancels the previous user's picture still loading
		return
	avatar.updatePath(url)


const TYPE_URL := 1
const TYPE_RECORD := 2


## Avatar.upgradeUrlResolution: a social avatar (Google / Facebook Graph) url asking for a size x size picture (the
## server's urls embed a small one, blurry when shown big); other urls unchanged
static func upgradeUrlResolution(p_url: String, size: int = 480) -> String:
	if not p_url.begins_with("http"):
		return p_url  # custom_x_y, local path...
	var re := RegEx.new()
	# Google (lh3.googleusercontent.com / ggpht.com): =s96-c / =s96 / =w96-h96 suffix
	if p_url.contains("googleusercontent.com") or p_url.contains("ggpht.com"):
		re.compile("(?i)=s\\d+(-c)?$")
		if re.search(p_url):
			return re.sub(p_url, "=s%d$1" % size)
		re.compile("(?i)=w\\d+-h\\d+(-c)?$")
		if re.search(p_url):
			return re.sub(p_url, "=s%d$1" % size)
		return p_url + "=s%d-c" % size if not p_url.contains("?") else p_url  # .../a/<id>: no size suffix
	# Facebook Graph picture endpoint (signed fbcdn urls cannot be changed)
	if p_url.contains("graph.facebook.com") and p_url.contains("/picture"):
		re.compile("(?i)[?&](width|height|type)=")
		if re.search(p_url):
			re.compile("(?i)([?&])(width|height)=\\d+")
			var out := re.sub(p_url, "$1$2=%d" % size, true)
			re.compile("(?i)([?&])type=[^&]*")
			return re.sub(out, "$1width=%d&height=%d" % [size, size], true)
		return p_url + ("&" if p_url.contains("?") else "?") + "width=%d&height=%d" % [size, size]
	return p_url


## Avatar.TYPE.RECORD: personal_record_icon_<id>.png on avatar_bg, 80 % of the border
func _setRecordAvatar(avatarId: int) -> void:
	if _objectAvatar:
		_objectAvatar.queue_free()
		_objectAvatar = null
	_defaultBg.visible = avatarId >= 0
	if avatarId < 0:
		return
	defaultAvatar.visible = false
	avatar.visible = false
	var tex := ResMgr.getTexture("personal_record_icon_%d.png" % avatarId)
	if tex == null:
		return
	_objectAvatar = TextureRect.new()
	_objectAvatar.name = "objectAvatar"
	_objectAvatar.texture = tex
	_objectAvatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_objectAvatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# NonBorder: half the adapted size (Avatar.js _checkAndCreateRecordAvatar), i.e. half the picture
	var target := _holder.size * 0.5 if _boxSizing == BoxSizing.NonBorder else _borderSize * 0.8
	var s := minf(target.x / tex.get_size().x, target.y / tex.get_size().y)
	_objectAvatar.size = tex.get_size() * s
	_objectAvatar.position = (_holder.size - _objectAvatar.size) * 0.5
	_holder.add_child(_objectAvatar)
	_clipCircle(_objectAvatar)


func getUrl() -> String:
	return url


func onFinishLoad(ok: bool) -> void:
	if _objectAvatar:
		return
	defaultAvatar.visible = not ok
	avatar.visible = ok


func setUserID(id: int, _update: bool = false) -> void:
	userID = id


func getUserID() -> int:
	return userID


func getWidth() -> float:
	return _borderSize.x


func getHeight() -> float:
	return _borderSize.y


func setBorderVisible(v: bool) -> void:
	border.visible = v


func setBoxSizing(t: int) -> void:
	_boxSizing = t


## adaptWithSize(w, h): scale so the border (ContentBox: the border minus its padding) fits w x h. NonBorder: no
## border, the picture at the default avatar's size fills all of w x h (Avatar.js: widgetSize = _defaultSize)
func adaptWithSize(w: float, h: float) -> void:
	var widget := _borderSize
	if _boxSizing == BoxSizing.ContentBox:
		widget -= Vector2(padding["left"] + padding["right"], padding["top"] + padding["bottom"])
	elif _boxSizing == BoxSizing.NonBorder:
		border.visible = false
		var def := defaultAvatar.texture.get_size() if defaultAvatar.texture else _holder.size
		_holder.size = def
		_holder.position = -def * 0.5
		for c: Control in [_defaultBg, defaultAvatar, avatar]:
			c.position = Vector2.ZERO
			c.size = def
			_clipCircle(c)
		avatar.pivot_offset = def * 0.5
		widget = def
	var s := minf(w / widget.x, h / widget.y) if widget.x > 0 and widget.y > 0 else 1.0
	scale = Vector2(s, s)


# ──────────────────────── spine HUD (ItemHUDConfigData.checkIsSpineHUD) ────────────────────────

const SPINE_HUD_BORDERS := {
	"Avatar_VIP_Gold_Round.png": ItemConstants.ITEM_ID.VIP_GOLD_HUD,
	"Avatar_VIP_Gold_Square.png": ItemConstants.ITEM_ID.VIP_GOLD_HUD,
	"Avatar_VIP_Platinum_Round.png": ItemConstants.ITEM_ID.VIP_PLATINUM_HUD,
	"Avatar_VIP_Platinum_Square.png": ItemConstants.ITEM_ID.VIP_PLATINUM_HUD,
	"Avatar_VIP_Diamond_Round.png": ItemConstants.ITEM_ID.VIP_DIAMOND_HUD,
	"Avatar_VIP_Diamond_Square.png": ItemConstants.ITEM_ID.VIP_DIAMOND_HUD,
}

var hudId := -1
var spineAvatar: SpineSprite = null


static func checkIsSpineHUD(p_hudId: int) -> bool:
	var ID := ItemConstants.ITEM_ID
	return p_hudId in [ID.VIP_GOLD_HUD, ID.VIP_PLATINUM_HUD, ID.VIP_DIAMOND_HUD]


## ItemHUDConfigData.getSpineHUD: the atlas of a VIP HUD
static func getSpineHUD(p_hudId: int) -> String:
	var ID := ItemConstants.ITEM_ID
	match p_hudId:
		ID.VIP_GOLD_HUD:
			return Res.spine_avatar_vip_gold_atlas
		ID.VIP_PLATINUM_HUD:
			return Res.spine_avatar_vip_platinum_atlas
		ID.VIP_DIAMOND_HUD:
			return Res.spine_avatar_vip_diamond_atlas
	return ""


func _initSpineAvatar() -> void:
	hudId = SPINE_HUD_BORDERS.get(borderName.trim_prefix("#"), -1)
	if not checkIsSpineHUD(hudId):
		return
	spineAvatar = SpineUtils.createFromAtlas(getSpineHUD(hudId))
	if spineAvatar == null:
		return
	spineAvatar.name = "spineAvatar"
	spineAvatar.z_index = 1
	add_child(spineAvatar)
	spineAvatar.get_animation_state().set_animation("square" if type == AVATAR_TYPE_SQUARE else "round", true, 0)
	setBorderVisible(false)


func removeSpineAvatar() -> void:
	if spineAvatar:
		spineAvatar.queue_free()
		spineAvatar = null
		setBorderVisible(true)
