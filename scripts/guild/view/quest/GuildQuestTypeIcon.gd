## GuildQuestTypeIcon — ported from src/game/guild/view/guild-quest/GuildQuestTypeIcon.js (layout Ccs.GuildQuestTypeIcon)
## The quest type icon on its round background (gun catch icons tilted -45 degrees); _nodeTimer holds the quest
## icon's countdown ring. UIUtils.setContainer: the node is 90 x 90, pivot at the centre.
class_name GuildQuestTypeIcon
extends BaseNode


static func create() -> GuildQuestTypeIcon:
	var icon := GuildQuestTypeIcon.new()
	icon.syncAllChild(Ccs.GuildQuestTypeIcon)
	GuildQuestUi.setContainer(icon, icon.ui("_layoutRoot"))
	icon._initUI()
	return icon


## the layout's nested GuildQuestTypeIcon instance (`placeholder`) becomes this class; its origin stays the Cocos
## anchor point (the icon's centre)
static func adoptFrom(placeholder: Control) -> GuildQuestTypeIcon:
	var icon := GuildQuestTypeIcon.new()
	EventUiUtils.adopt(icon, placeholder)
	icon._initUI()
	return icon


func _initUI() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	GuildQuestUi.applyTextures(self, "GuildQuestTypeIcon")


func setData(quest: GuildQuestItemData) -> void:
	var img := ui("_imgIcon") as TextureRect
	var icon := quest.getIcon()
	if icon != "" and ResMgr.getTexture(icon):
		img.texture = ResMgr.getTexture(icon)
		var sz := img.texture.get_size()
		UIUtils.setCocosWidth(img, sz.x)
		UIUtils.setCocosHeight(img, sz.y)
	img.scale = Vector2.ONE
	EventUiUtils.fitMin(img, 75, 75, false)
	img.pivot_offset = img.size * 0.5
	img.rotation_degrees = -45 if quest.getType() == GuildConstants.QUEST_TYPE.GUN_CATCH else 0


func getNodeTimer() -> Control:
	return ui("_nodeTimer")
