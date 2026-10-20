## Event22RewardLayer — ported from src/game/event/event22/view/Event22RewardLayer.js (Event22RewardLayer +
## Event22RewardLayer.show); the special variant is Event22RewardLayerSpecial.
class_name Event22RewardLayer
extends InboxRewardLayer


func getDelegate() -> Object:
	return Event22Module.getInstance().getPopup()


## Event22RewardLayer.show(items, layerDelegate, callback, isSpecialGift)
static func showLayer(items: Array, layerDelegate: Object = null, callback: Callable = Callable(),
		isSpecialGift: bool = false) -> InboxRewardLayer:
	if items.is_empty():
		return null
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.get_node_or_null("Event22RewardLayer"):
		return null
	var popup: InboxRewardLayer = Event22RewardLayerSpecial.new() if isSpecialGift else Event22RewardLayer.new()
	popup.setItems(items)
	popup.setCallback(callback)
	popup.setDelegate(layerDelegate)
	popup.name = "Event22RewardLayer"
	popup.z_index = 10
	parent.add_child(popup)
	popup.show_layer()
	return popup
