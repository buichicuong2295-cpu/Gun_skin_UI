## EndlessBossOfferPaymentChannel — ported from src/game/endless-boss/view/home/EndlessBossOfferPaymentChannel.js
## (Event15ChannelPanel) The pay channel panel of the boss offer popup: like the forge one, but the offer price is
## fixed: only the channels having a pack of that price, looked up in the shared Gold shop (SHOP_GOLD) as
## ProphecyOfferNodePay. The popup loads it itself (loadChannels), not again on entering the tree.
class_name EndlessBossOfferPaymentChannel
extends Event15ChannelPanel

var _price := 0.0
var _selectCallback: Callable = Callable()


func setPrice(price: float) -> void:
	_price = price


## callback(channel)
func setSelectCallback(callback: Callable) -> void:
	_selectCallback = callback


func loadChannels() -> void:
	clearChannelsWidget()
	_syncData()


func getChannels() -> Array:
	var shopData := ShopModule.getInstance().getCacheShopData(ShopConstant.SHOP_TYPE.SHOP_GOLD)
	if shopData == null or _price <= 0:
		return []
	var channels := shopData.getChannelsHasPrice(_price)
	ShopModuleData.getInstance().sortChannels(channels)
	return channels


func getDefaultChannel() -> int:
	var shopData := ShopModule.getInstance().getCacheShopData(ShopConstant.SHOP_TYPE.SHOP_GOLD)
	return shopData.getDefaultChannel() if shopData else -1


func onSelectChannel(channel: int) -> void:
	if _selectedChannel == channel:
		return
	_selectedChannel = channel
	updateState()
	if _selectCallback.is_valid():
		_selectCallback.call(_selectedChannel)


## (onEnterTransitionDidFinish: the popup loads the channels itself)
func _ready() -> void:
	pass
