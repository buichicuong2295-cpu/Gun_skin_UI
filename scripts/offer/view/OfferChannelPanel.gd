## OfferChannelPanel — ported from src/offer/view/layer/OfferPaymentChannel.js (OfferChannelPanel + OfferPaymentChannel,
## layouts Ccs.OfferChannelPanel / Ccs.OfferPaymentChannel): the payment channels of the shop in a row (85 apart, the
## panel 40 + 85 per channel wide), the selected one ticked, the others shadowed. A tap selects a channel and tells the
## delegate (setPayChannel(channel)); the default channel is selected once in the tree (onEnterTransitionDidFinish).
## Zero-size node, origin = the panel centre.
class_name OfferChannelPanel
extends BaseNode

var _imgPanel: Control
var _delegate: Object = null
var _selectedChannel := 0
var _channels: Array = []  # ChannelWidget


static func create() -> OfferChannelPanel:
	var p := OfferChannelPanel.new()
	p.syncAllChild(Ccs.OfferChannelPanel)
	p.size = Vector2.ZERO
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p._imgPanel = p.ui("_imgPanel")
	p._imgPanel.mouse_filter = Control.MOUSE_FILTER_STOP  # enableTouched: swallows the taps around the icons
	return p


func setDelegate(d: Object) -> void:
	_delegate = d


func _ready() -> void:
	_syncData()


func getSelectedChannel() -> int:
	return _selectedChannel


func _syncData() -> void:
	for c in _channels:
		if is_instance_valid(c):
			c.queue_free()
	_channels = []
	var data := ShopModuleData.getInstance().getListChannelsData()
	const DX := 85.0
	var width := 40.0
	for info in data:
		var w := ChannelWidget.create(int(info.channel), onSelectChannel)
		_imgPanel.add_child(w)
		_channels.append(w)
		width += DX
	# the panel grows around its centre
	var center := _imgPanel.position + _imgPanel.size * 0.5
	_imgPanel.size.x = width
	_imgPanel.position.x = center.x - width * 0.5
	EventUiUtils.layoutHorizontal(_channels, Vector2(width * 0.5, _imgPanel.size.y * 0.5), DX)
	_selectedChannel = -1
	onSelectChannel(ShopModuleData.getInstance().getDefaultChannel())


func updateState() -> void:
	var ids := _channels.map(func(c): return c.getChannel())
	if not ids.has(_selectedChannel) and not ids.is_empty():
		_selectedChannel = ids[0]
	for c in _channels:
		c.setIsSelected(c.getChannel() == _selectedChannel)
	visible = not _channels.is_empty()


func onSelectChannel(channel: int) -> void:
	if _selectedChannel == channel:
		return
	_selectedChannel = channel
	updateState()
	if _delegate and _delegate.has_method("setPayChannel"):
		_delegate.setPayChannel(_selectedChannel)


## OfferPaymentChannel: a channel logo (fitted in 73 x 74), the tick when selected, the shadow otherwise
class ChannelWidget extends BaseNode:
	var _channel := 0
	var _callback := Callable()

	static func create(channel: int, callback: Callable) -> ChannelWidget:
		var w := ChannelWidget.new()
		w.syncAllChild(Ccs.OfferPaymentChannel)
		w.size = Vector2.ZERO
		w.mouse_filter = Control.MOUSE_FILTER_IGNORE
		w._channel = channel
		w._callback = callback
		var img: TextureRect = w.ui("_imgChannel")
		var tex := ResMgr.getFrame(ShopConstant.channelToLogo(channel))
		if tex:
			img.texture = tex
			(w.ui("_imgShadow") as NinePatchRect).texture = tex
			var s := minf(73.0 / tex.get_width(), 74.0 / tex.get_height())
			img.pivot_offset = img.size * 0.5
			img.scale = Vector2.ONE * s
		w.ui("_imgCheck").visible = false
		w.ui("_imgShadow").visible = false
		img.mouse_filter = Control.MOUSE_FILTER_STOP
		var base := img.scale
		img.gui_input.connect(func(e: InputEvent):
			if not (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT):
				return
			img.scale = base * 0.95 if e.pressed else base
			if not e.pressed and Rect2(Vector2.ZERO, img.size).has_point(e.position) and w._callback.is_valid():
				w._callback.call(w._channel))
		return w

	func getChannel() -> int:
		return _channel

	func setIsSelected(on: bool) -> void:
		ui("_imgCheck").visible = on
		ui("_imgShadow").visible = not on
