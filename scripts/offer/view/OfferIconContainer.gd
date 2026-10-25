## OfferIconContainer — src/offer/view/OfferIconContainer.js: the offer icons stacked top-down (ICON_HEIGHT + dy each),
## an icon running out leaves the stack (onIconHide -> the hide callback, e.g. the room column relayout).
## Origin = the top-left of the stack (size = ICON_WIDTH x the stack height), the icons centred in it.
class_name OfferIconContainer
extends Control

var _icons: Array = []
var _dy := 5.0
var _iconWidth := OfferConstant.ICON_WIDTH
var _iconHeight := OfferConstant.ICON_HEIGHT
var _onIconHideCallback: Callable = Callable()


func _init(iconWidth: float = OfferConstant.ICON_WIDTH, iconHeight: float = OfferConstant.ICON_HEIGHT) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	name = "_offerIconContainer"
	_iconWidth = iconWidth
	_iconHeight = iconHeight


func setDY(dy: float) -> void:
	_dy = dy


func onIconHide(icon: Node) -> void:
	if icon and icon.has_method("getID"):
		removeIcon(icon.getID())
		if _onIconHideCallback.is_valid():
			_onIconHideCallback.call()


func setOnIconHideCallback(cb: Callable) -> void:
	_onIconHideCallback = cb


func getNIcons() -> int:
	return _icons.size()


## the stack height (Cocos content size height: ICON_HEIGHT per icon)
func getHeight() -> float:
	return _iconHeight * _icons.size()


## the stack's bottom right `right` from the right of win and `bottom` above its bottom (in the parent, the stack
## scaled); (port, asked for) when `avoid` is shown and the stack would overlap it (the mini-games' age rating badge
## bottom right), the stack's last icon (the dy between the icons is not in the height) goes up to `gap` above its top
func layoutBottomRight(win: Vector2, right: float, bottom: float, avoid: Control = null, gap: float = 6.0) -> void:
	var sz := Vector2(_iconWidth, getHeight()) * scale
	var r := Rect2(Vector2(win.x - right - sz.x, win.y - bottom - sz.y), sz)
	var parent := get_parent() as CanvasItem
	if parent and is_instance_valid(avoid) and avoid.is_visible_in_tree():
		var a := parent.get_global_transform().affine_inverse() * avoid.get_global_transform() * Rect2(Vector2.ZERO, avoid.size)
		var stackH := sz.y + _dy * maxi(_icons.size() - 1, 0) * scale.y
		if a.intersects(Rect2(r.position, Vector2(sz.x, stackH))):
			r.position.y = a.position.y - gap - stackH
	position = r.position


func _layout() -> void:
	size = Vector2(_iconWidth, getHeight())
	var y := _iconHeight * 0.5 + 1
	for icon in _icons:
		if is_instance_valid(icon):
			icon.position = Vector2(_iconWidth * 0.5, y)
			y += _iconHeight + _dy


func _clear() -> void:
	for c in get_children():
		c.queue_free()
	_icons = []


func removeIcon(id: int) -> void:
	_icons = _icons.filter(func(i): return is_instance_valid(i) and i.getID() != id)
	_layout()


func setIcons(icons: Array) -> void:
	_clear()
	for icon in icons:
		if icon == null or not is_instance_valid(icon):
			continue
		if icon.get_parent():
			icon.get_parent().remove_child(icon)
		if icon.has_method("setDelegate"):
			icon.setDelegate(self)
		add_child(icon)
		_icons.append(icon)
	_layout()


func getIcons() -> Array:
	return _icons
