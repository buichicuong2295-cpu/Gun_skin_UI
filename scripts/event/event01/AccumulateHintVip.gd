## AccumulateHintVip — ported from src/game/event/event01/ui/accumulateHintVip.js (layout Res.EVENT01_HINT_VIP)
## Item name, description and "+N days" bubble shown while a milestone gift is held.
class_name AccumulateHintVip
extends BaseNode

var itemID: int = 0
var imageBgr: Control
var spriteBoxItem: Node
var imageIcon: Control
var labelContent: Label
var SpriteDate: Node2D
var labelNum: Label
var labelItemName: Label


static func create() -> AccumulateHintVip:
	var h := AccumulateHintVip.new()
	h.syncAllChild(Res.EVENT01_HINT_VIP)
	LayoutUtils.freezeAnchors(h._rootNode)
	h.imageBgr = h.ui("imageBgr")
	h.spriteBoxItem = h.ui("spriteBoxItem")
	h.imageIcon = h.ui("imageIcon")
	h.labelContent = h.ui("labelContent")
	h.SpriteDate = h.ui("SpriteDate")
	h.labelNum = h.ui("labelNum")
	h.labelItemName = h.ui("labelItemName")
	h.labelNum.text = "..."
	return h


func _boxSize() -> Vector2:
	if spriteBoxItem is Sprite2D and (spriteBoxItem as Sprite2D).texture:
		return (spriteBoxItem as Sprite2D).texture.get_size() * (spriteBoxItem as Sprite2D).scale
	if spriteBoxItem is Control:
		return (spriteBoxItem as Control).size
	return Vector2.ZERO


func setInfo(id: int, resImage: String) -> void:
	itemID = id
	Utility.reloadImageTexture(imageIcon, resImage)
	var box := _boxSize()
	if imageIcon.size.x > 0 and imageIcon.size.y > 0:
		var s: float = min(box.x / imageIcon.size.x, box.y / imageIcon.size.y)
		if s < 1.0:
			imageIcon.scale = Vector2(s, s)
	var itemConfig := ItemsManager.getInstance().getItemConfig(id)
	if itemConfig:
		labelContent.text = ItemHint._getHtmlDescription(itemConfig)  # getCommonDescription
		TextUtils.adjustFontSizeWithArea(labelContent, Vector2(153.54, 52))
		labelItemName.text = itemConfig.getName()
	var days := AccumulatePayModule.getInstance().getTimeConst(itemID)
	# TODO(GĐ3): DataLobbyModule.getRewardItemDay(itemID) when the event gives no duration
	if days > 0:
		labelNum.text = "+" + str(days) + " " + Localization.text("day_text")
		SpriteDate.visible = true
	else:
		SpriteDate.visible = false
	if GC.DEFAULT_LANGUAGE == LangsConfig.MM:
		LabelStyle.setFontSize(labelContent, 15)
	elif GC.DEFAULT_LANGUAGE == LangsConfig.RU:
		LabelStyle.setFontSize(labelContent, 15)
		LabelStyle.setFontSize(labelNum, 15)


func runActionShow() -> void:
	imageBgr.pivot_offset = imageBgr.size * 0.5
	imageBgr.scale = Vector2(0.1, 0.1)
	imageBgr.modulate.a = 100 / 255.0
	var t := imageBgr.create_tween()
	t.tween_property(imageBgr, "scale", Vector2(1.1, 1.1), 0.2)
	t.tween_property(imageBgr, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	imageBgr.create_tween().tween_property(imageBgr, "modulate:a", 1.0, 0.4)
