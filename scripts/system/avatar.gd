## Avatar — ported core of src/game/system/logic/Avatar.js
## Circle (border ica_avatar.png, picture clipped to a circle) or square (avatar_frame_square.png, picture inside the
## 8 px border); default avatar until the URL picture is loaded (AsyncSprite, disk cache).
## The node's origin is the avatar centre (JS anchor 0.5): position it at the Cocos point, adaptWithSize scales it.
## TODO(GĐ2): HUD borders / spine HUDs (setHUD), custom & record avatars (custom_<type>_<id>), user-id updates
##            (AvatarModule), big avatar popup, facebook avatar.
class_name Avatar
extends Control

const AVATAR_TYPE_CIRCLE := 1
const AVATAR_TYPE_SQUARE := 2
const SQUARE_BORDER_THICKNESS := 8.0
const BoxSizing := {"BorderBox": 1, "ContentBox": 2, "NonBorder": 3}

static var _circleMask: Texture2D = null

var type := AVATAR_TYPE_CIRCLE
var borderName := ""
var url := ""
var userID := -1
var border: TextureRect
var defaultAvatar: TextureRect
var avatar: AsyncSprite
var _clipper: TextureRect = null
var _boxSizing: int = BoxSizing.BorderBox
var _borderSize := Vector2.ZERO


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
	var defTex := ResMgr.getTexture(Res.default_avatar)
	var inner: Vector2
	if type == AVATAR_TYPE_SQUARE:
		inner = _borderSize - Vector2.ONE * SQUARE_BORDER_THICKNESS
	else:
		inner = defTex.get_size() if defTex else _borderSize
	# picture holder: circle -> clipped by a round mask (cc.ClippingNode + drawSolidCircle)
	var holder: Control
	if type == AVATAR_TYPE_CIRCLE:
		_clipper = TextureRect.new()
		_clipper.texture = _getCircleMask()
		_clipper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_clipper.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		_clipper.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_clipper.size = inner
		_clipper.position = -inner * 0.5
		add_child(_clipper)
		holder = _clipper
	else:
		holder = Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.size = inner
		holder.position = -inner * 0.5
		add_child(holder)
	defaultAvatar = TextureRect.new()
	defaultAvatar.texture = defTex
	defaultAvatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	defaultAvatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED  # UIUtils.scaleToFitFill
	defaultAvatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	defaultAvatar.size = inner
	holder.add_child(defaultAvatar)
	avatar = AsyncSprite.create(inner, onFinishLoad)
	avatar.visible = false
	holder.add_child(avatar)
	add_child(border)  # border above the picture
	border.position = -_borderSize * 0.5


func _image(frame: String) -> TextureRect:
	var img := TextureRect.new()
	img.texture = ResMgr.getTexture(frame)
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if img.texture:
		img.size = img.texture.get_size()
	return img


static func _getCircleMask() -> Texture2D:
	if _circleMask == null:
		var g := Gradient.new()
		g.set_color(0, Color.WHITE)
		g.set_color(1, Color(1, 1, 1, 0))
		g.set_offset(0, 0.985)
		g.set_offset(1, 1.0)
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 256
		t.height = 256
		_circleMask = t
	return _circleMask


func updateAvatar(p_url: String) -> void:
	url = p_url if p_url != null else ""
	if url == "" or url.contains("custom"):
		# custom avatars (custom_<type>_<id>) come with the item / record avatar port
		defaultAvatar.visible = true
		avatar.visible = false
		return
	avatar.updatePath(url)


func getUrl() -> String:
	return url


func onFinishLoad(ok: bool) -> void:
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


## adaptWithSize(w, h): scale so the border (or only the picture, ContentBox) fits w x h
func adaptWithSize(w: float, h: float) -> void:
	var widget := _borderSize
	if _boxSizing == BoxSizing.NonBorder:
		border.visible = false
	var s := minf(w / widget.x, h / widget.y) if widget.x > 0 and widget.y > 0 else 1.0
	scale = Vector2(s, s)
