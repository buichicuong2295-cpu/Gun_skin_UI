## Event15ChannelPanel — ported from src/game/event/event15/view/Event15PaymentChannel.js (Event15ChannelPanel +
## Event15PaymentChannel as the inner Channel). The pay channels having a price of the piggy packs, one logo each
## (the selected one checked), the default channel first selected; a choice tells the piggy bank
## (Event15Manager.setCurrentPayChannel) and sends ON_CHANGE_CHANNEL with the channel's piggy packs.
## Subclasses (ProphecyPaymentChannel, the card collection / endless boss / NocIndex shops) override getChannels,
## getDefaultChannel, onSelectChannel and updateState.
class_name Event15ChannelPanel
extends BaseNode

const ON_CHANGE_CHANNEL := "EVENT15_ON_CHANGE_CHANNEL"

var _selectedChannel := 0
var _channels: Array = []  # Channel[]
var _channelsData: Array = []  # PaymentChannelInfo[]
var _imgPanel: Control


static func create() -> Event15ChannelPanel:
	var p := Event15ChannelPanel.new()
	p.bindLayout()
	return p


## the layout as a zero-size widget (the panel centred on the node)
func bindLayout() -> void:
	syncAllChild(Res.EVENT15_PAYMENT_PANEL_CCS)
	size = Vector2.ZERO
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	LayoutUtils.freezeAnchors(_rootNode)
	_imgPanel = ui("_imgPanel")
	_imgPanel.mouse_filter = Control.MOUSE_FILTER_STOP


## a layout that instances the panel (e.g. ProphecyLayer._layoutChannel): the panel takes the instance
func adoptLayout(placeholder: Control) -> void:
	EventUiUtils.adopt(self, placeholder)
	_imgPanel = ui("_imgPanel")
	_imgPanel.mouse_filter = Control.MOUSE_FILTER_STOP


## onEnterTransitionDidFinish
func _ready() -> void:
	_syncData.call_deferred()


func clearChannelsWidget() -> void:
	for c in _channels:
		if is_instance_valid(c):
			c.queue_free()
	_channels = []


## the channels with a price of a piggy pack (no duplicates, SMS / the default first)
func getChannels() -> Array:
	var shopData := ShopModuleData.getInstance()
	var channels := []
	var packs := Event15Data.getInstance().getRewards()
	if packs:
		for pack in packs.rewards:
			for c in shopData.getChannelsHasPrice(pack.price):
				if not channels.has(c):
					channels.append(c)
	shopData.sortChannels(channels)
	return channels


func getDefaultChannel() -> int:
	return ShopModuleData.getInstance().getDefaultChannel()


func getChannelCnt() -> int:
	return _channels.size()


func _syncData() -> void:
	if not is_inside_tree():
		return
	_channelsData = getChannels()
	clearChannelsWidget()
	for info in _channelsData:
		var channel := Channel.create()
		channel.setChannel(info.channel)
		channel.setCallback(onSelectChannel)
		_channels.append(channel)
		_imgPanel.add_child(channel)
	EventUiUtils.layoutHorizontal(_channels, _imgPanel.size * 0.5, 85)
	_selectedChannel = 0
	onSelectChannel(getDefaultChannel())
	updateState()


## the selected channel checked (the first one when the selection is gone); hidden without channels
func updateState() -> void:
	var ids := _channels.map(func(c): return c.getChannel())
	if not ids.has(_selectedChannel):
		_selectedChannel = ids[0] if ids.size() > 0 else 0
	for c in _channels:
		c.setIsSelected(c.getChannel() == _selectedChannel)
	visible = _channels.size() > 0


func getSelectedChannel() -> int:
	return _selectedChannel


func onSelectChannel(channel: int) -> void:
	if _selectedChannel == channel:
		return
	_selectedChannel = channel
	updateState()
	Event15Manager.getInstance().setCurrentPayChannel(channel)
	var info = null
	for d in _channelsData:
		if d.channel == channel:
			info = d
	if info == null:
		return  # (no shop info of that channel: the JS stops on it)
	var packs: Array = ShopConstant.checkAndFilterPacks(info.getListPacks(), ShopConstant.SHOP_TYPE.SHOP_FISHY_BANK)
	EventBus.dispatchCustomEvent(ON_CHANGE_CHANNEL, {"packs": packs})


# ──────────────────────── Event15PaymentChannel ────────────────────────

## a channel logo (73 x 74 at most): checked when selected, a shadow over it otherwise
class Channel extends BaseNode:
	var _channel := 0
	var _callback: Callable
	var _imgChannel: Control
	var _imgShadow: Control
	var _imgCheck: Control

	static func create() -> Channel:
		var c := Channel.new()
		c.syncAllChild(Res.EVENT15_PAYMENT_CHANNEL_CCS)
		c.size = Vector2.ZERO
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		LayoutUtils.freezeAnchors(c._rootNode)
		c._imgChannel = c.ui("_imgChannel")
		c._imgShadow = c.ui("_imgShadow")
		c._imgCheck = c.ui("_imgCheck")
		c._imgCheck.visible = false
		c._imgShadow.visible = false
		c._imgChannel.mouse_filter = Control.MOUSE_FILTER_STOP
		c._imgChannel.gui_input.connect(c._onInput)
		return c

	func _onInput(e: InputEvent) -> void:
		if not (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT):
			return
		var s: float = _imgChannel.get_meta(&"_fit", 1.0)
		if e.pressed:
			_imgChannel.scale = Vector2.ONE * s * 0.95
		else:
			_imgChannel.scale = Vector2.ONE * s
			if Rect2(Vector2.ZERO, _imgChannel.size).has_point(e.position) and _callback.is_valid():
				_callback.call(_channel)

	func setCallback(cb: Callable) -> void:
		_callback = cb

	func setChannel(channel: int) -> void:
		_channel = channel
		var icon := ShopConstant.channelToLogo(channel)
		Utility.reloadImageTexture(_imgChannel, icon)
		Utility.reloadImageTexture(_imgShadow, icon)
		_adjust()

	func _adjust() -> void:
		var cur := _imgChannel.size
		if cur.x <= 0 or cur.y <= 0:
			return
		var s := minf(73 / cur.x, 74 / cur.y)
		_imgChannel.pivot_offset = cur * 0.5
		_imgChannel.scale = Vector2(s, s)
		_imgChannel.set_meta(&"_fit", s)

	func setIsSelected(isSelected: bool) -> void:
		_imgCheck.visible = isSelected
		_imgShadow.visible = not isSelected

	func getChannel() -> int:
		return _channel

	func getIconSize() -> Vector2:
		return _imgChannel.size
