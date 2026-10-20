## RewardManager — ported from src/reward/RewardManager.js
## SceneManager.getSubPopupLayer() is the running scene here, with SCENE_CONSTANT.ZORDER.SUB_POPUP.
class_name RewardManager
extends RefCounted

const SUB_POPUP_ZORDER := 1000  # SCENE_CONSTANT.ZORDER.SUB_POPUP


## items: RewardItemData[]
static func showClaimItemLayer(items: Array, callback: Callable = Callable()) -> ClaimItemLayer:
	var layer := createClaimItemLayer(items)
	if layer == null:
		return null
	if callback.is_valid():
		layer.setHideCallback(callback)
	layer.show_layer()
	return layer


static func createClaimItemLayer(items: Array) -> ClaimItemLayer:
	if items.is_empty():
		return null
	var parent := PopupManager.getParentForPopup()
	if parent == null:
		return null
	var layer := ClaimItemLayer.create()
	layer.z_index = SUB_POPUP_ZORDER
	parent.add_child(layer)
	layer.setItems(items)
	return layer
