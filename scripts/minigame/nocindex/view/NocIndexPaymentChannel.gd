## NocIndexPaymentChannel — ported from src/game/mini-game/menu/nocindex/view/funding/NocIndexPaymentChannel.js
## (Event15ChannelPanel) The pay channel rail of the funding tab / the offer popup: the channels of the Gold shop
## cache (NocIndexManager.getPaymentShopData, every channel with a pack), its default channel first. A choice tells the
## delegate (NocIndexPaymentChannelDelegate: onSelectChannel(channel), updateChannelPanelVisible()).
class_name NocIndexPaymentChannel
extends Event15ChannelPanel

var _delegate: Object = null


static func createPanel() -> NocIndexPaymentChannel:
	var p := NocIndexPaymentChannel.new()
	p.name = "NocIndexPaymentChannel"
	p.bindLayout()
	return p


func setDelegate(d: Object) -> void:
	_delegate = d


## clear the channel widgets, the channels again; selectedChannel kept when it is still there
func loadChannels(selectedChannel = null) -> void:
	var keep: int = int(selectedChannel) if selectedChannel != null else _selectedChannel
	clearChannelsWidget()
	_syncData()
	if _selectedChannel != keep and _channelsData.any(func(c): return c.channel == keep):
		onSelectChannel(keep)


## priceId 0: every channel with at least one pack
func getChannels() -> Array:
	var shopData = NocIndexManager.getInstance().getPaymentShopData()
	return shopData.getChannelsHasPrice(0) if shopData else []


func getDefaultChannel() -> int:
	var shopData = NocIndexManager.getInstance().getPaymentShopData()
	return shopData.getDefaultChannel() if shopData else 0


func updateState() -> void:
	super()
	if _delegate and _delegate.has_method(&"updateChannelPanelVisible"):
		_delegate.updateChannelPanelVisible()


func onSelectChannel(channel: int) -> void:
	if _selectedChannel == channel:
		return
	_selectedChannel = channel
	updateState()
	if _delegate and _delegate.has_method(&"onSelectChannel"):
		_delegate.onSelectChannel(channel)


## (the host loads the channels itself: loadChannels)
func _ready() -> void:
	pass
