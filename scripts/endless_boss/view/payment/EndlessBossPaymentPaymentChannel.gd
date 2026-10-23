## EndlessBossPaymentPaymentChannel — ported from src/game/endless-boss/view/payment/EndlessBossPaymentPaymentChannel.js
## (Event15ChannelPanel) The pay channels of the forge shop (SHOP_ENDLESS_BOSS shop info of EndlessBossPaymentData),
## the default one first selected; the payment tab is the delegate (EndlessBossPaymentPaymentChannelDelegate:
## onSelectChannel(channel), updateChannelPanelVisible()).
class_name EndlessBossPaymentPaymentChannel
extends Event15ChannelPanel

var _delegate: Object = null


func setDelegate(delegate: Object) -> void:
	_delegate = delegate


## the channel widgets cleared, then the channels again (a default channel chosen -> the delegate)
func loadChannels() -> void:
	clearChannelsWidget()
	_syncData()


func getChannelCnt() -> int:
	return _channels.size()


func getChannels() -> Array:
	var shopData := EndlessBossManager.getInstance().getPaymentData().getShopData()
	if shopData == null:
		return []
	return shopData.getChannelsHasPrice(0)


func getDefaultChannel() -> int:
	var shopData := EndlessBossManager.getInstance().getPaymentData().getShopData()
	return shopData.getDefaultChannel() if shopData else -1


func updateState() -> void:
	super()
	if _delegate and is_instance_valid(_delegate):
		_delegate.updateChannelPanelVisible()


func onSelectChannel(channel: int) -> void:
	if _selectedChannel == channel:
		return
	_selectedChannel = channel
	updateState()
	if _delegate and is_instance_valid(_delegate):
		_delegate.onSelectChannel(channel)
