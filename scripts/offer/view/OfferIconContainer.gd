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
