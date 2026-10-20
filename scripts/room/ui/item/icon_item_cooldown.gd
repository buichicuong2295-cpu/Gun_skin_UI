## IconItemCooldown — GuiUserInRoom.js: the small item picture + "using" ring shown on a seat (x2 exp, anti bomb)
class_name IconItemCooldown
extends ItemSkill


func _init(p_itemId: int = 0) -> void:
	super(p_itemId, 0)
	name = "IconItemCooldown"
	Utility.reloadImageTexture(imageBgItem, RoomUtil.ITEM_SKILL_NAME + str(itemId) + ".png")
	imageBgItem.visible = true
	imageBg.position = -imageBg.pivot_offset  # imageBg.setPosition(0, 0): centred on the node


## the ring ends -> the icon hides (the seat removes it when the server stops the item)
func stopCountdown() -> void:
	_counting = false
	visible = false


func setIconScale(v: float) -> void:
	imageBg.scale = Vector2.ONE * v


func setIconRotation(v: float) -> void:
	imageBg.rotation_degrees = v
