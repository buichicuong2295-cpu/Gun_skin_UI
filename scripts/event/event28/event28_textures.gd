## Event28Textures — generated from src/game/_ccs/event/event28.js + event28/ranking.js (the _ccs ctors set these
## frames with UIUtils.setImageTexture / setSpriteTexture; the converted layouts carry no texture for them).
## apply(node, layout): the k-th node named N of that layout (not of a nested layout) gets the k-th frame listed
## for N; `layout` is the _ccs class name.
class_name Event28Textures
extends RefCounted

const TEXTURES := {
	"Event28Building": [
		["_spriteImage", "e28-train/building/NhaHatLon.png"],
		["_imgCheck", "icon_check_01.png"],
		["_imgBgNormal", "e28-train/slot_gif_on_building_center.png"],
		["_imgBgNormalLeft", "e28-train/slot_gif_on_building_side.png"],
		["_imgBgNormalRight", "e28-train/slot_gif_on_building_side.png"],
		["_imgBgSpecial", "e28-train/slot_gif_on_building_01_center.png"],
		["_imgBgSpecialLeft", "e28-train/slot_gif_on_building_01_side.png"],
		["_imgBgSpecialRight", "e28-train/slot_gif_on_building_01_side.png"],
		["_imgLight", "e28-train/FX_building.png"],
	],
	"Event28GiftItemWidget": [
		["_imgGiftIcon", "icon_tracker.png"],
	],
	"Event28GiftItemWidget2": [
		["_imgGiftIcon", "icon_tracker.png"],
	],
	"Event28GiftOptionItem": [
		["_imgSlotBg", "e28-train/gift-options/slot_gif_building.png"],
		["_imgSlotBgSelected", "e28-train/gift-options/select_slot_gif_building.png"],
	],
	"Event28GiftSelectPopup": [
		["_imgTitleBanner", "e28-train/banner_event.png"],
		["_imgBuilding", "e28-train/building/MuiCaMau.png"],
		["_imgButtonBg", "e28-train/button_select_gif.png"],
	],
	"Event28GoToButton": [
		["_imgBtn", "e28-train/button_12_city.png"],
		["_imgToken", "e28_token.png"],
	],
	"Event28Layer": [
		["_imgDarkTop", "e28-train/background_dark_top.png"],
		["_imgDarkBottom", "e28-train/background_dark_under.png"],
		["_imgToken", "e28_token.png"],
		["_btnHelp", "common_btn_help.png"],
		["_imgExit", "btn_exit_red.png"],
	],
	"Event28Map": [
		["_spriteRailway", "e28-train/ground/duong_ray_01.png"],
		["_spriteRailway2", "e28-train/ground/duong_ray_01.png"],
		["_spriteRailway", "e28-train/ground/duong_ray_01.png"],
		["_spriteRailway2", "e28-train/ground/duong_ray_01.png"],
		["_spriteRailway", "e28-train/ground/duong_ray_01.png"],
		["_spriteRailway2_0", "e28-train/ground/duong_ray_01.png"],
		["_spriteRailway", "e28-train/ground/duong_ray_01.png"],
		["_spriteRailway2_0_0", "e28-train/ground/duong_ray_01.png"],
		["_spriteRailway", "e28-train/ground/duong_ray_01.png"],
		["_spriteRailway2_0_0_0", "e28-train/ground/duong_ray_01.png"],
		["_spriteRailway", "e28-train/ground/duong_ray_01.png"],
		["_spriteRailway2_0_0_0_0", "e28-train/ground/duong_ray_01.png"],
		["_spriteRailway", "e28-train/ground/duong_ray_01.png"],
		["_spriteRailway2_0_0_0_0", "e28-train/ground/duong_ray_01.png"],
		["_grass1", "e28-train/ground/grass_slot.png"],
		["_grass2", "e28-train/ground/grass_slot.png"],
		["_grass3", "e28-train/ground/grass_slot.png"],
		["_grass4", "e28-train/ground/grass_slot.png"],
		["_grass5", "e28-train/ground/grass_slot.png"],
		["_grass6", "e28-train/ground/grass_slot.png"],
		["_grass7", "e28-train/ground/grass_slot.png"],
		["_grass8", "e28-train/ground/grass_slot.png"],
		["_flower1", "e28-train/ground/flower_01.png"],
		["_flower2", "e28-train/ground/flower_02.png"],
		["_flower3", "e28-train/ground/flower_03.png"],
		["_flower4", "e28-train/ground/flower_01.png"],
		["_flower5", "e28-train/ground/flower_02.png"],
		["_flower6", "e28-train/ground/flower_03.png"],
		["_flower7", "e28-train/ground/flower_02.png"],
		["_flower8", "e28-train/ground/flower_02.png"],
		["_flower9", "e28-train/ground/flower_01.png"],
		["_flower10", "e28-train/ground/flower_01.png"],
		["_flower11", "e28-train/ground/flower_01.png"],
		["_flower12", "e28-train/ground/flower_01.png"],
		["_flower13", "e28-train/ground/flower_01.png"],
		["_flower14", "e28-train/ground/flower_02.png"],
		["_flower15", "e28-train/ground/flower_02.png"],
		["_flower13_0", "e28-train/ground/flower_01.png"],
		["_flower14_0", "e28-train/ground/flower_02.png"],
		["_flower15_0", "e28-train/ground/flower_02.png"],
		["_flower15_0_0", "e28-train/ground/flower_02.png"],
		["_flower15_0_1", "e28-train/ground/flower_02.png"],
		["_tree", "e28-train/ground/tree.png"],
		["_tree", "e28-train/ground/tree.png"],
		["_tree", "e28-train/ground/tree.png"],
		["_tree", "e28-train/ground/tree.png"],
		["_tree_2", "e28-train/ground/tree.png"],
		["_tree_4", "e28-train/ground/tree.png"],
		["_tree_8", "e28-train/ground/tree.png"],
		["_tree_11", "e28-train/ground/tree.png"],
		["_tree_12_0", "e28-train/ground/tree.png"],
		["_tree_12_1", "e28-train/ground/tree.png"],
		["_tree", "e28-train/ground/tree.png"],
		["_tree", "e28-train/ground/tree.png"],
		["_tree", "e28-train/ground/tree.png"],
		["_tree", "e28-train/ground/tree.png"],
		["_tree_0", "e28-train/ground/tree.png"],
		["_tree", "e28-train/ground/tree.png"],
		["_tree", "e28-train/ground/tree.png"],
		["_tree", "e28-train/ground/tree.png"],
		["_tree_0", "e28-train/ground/tree.png"],
		["_tree", "e28-train/ground/tree.png"],
		["_tree", "e28-train/ground/tree.png"],
		["_tree", "e28-train/ground/tree.png"],
		["_tree", "e28-train/ground/tree.png"],
		["_tree_1", "e28-train/ground/tree.png"],
		["_tree_3", "e28-train/ground/tree.png"],
		["_tree_6", "e28-train/ground/tree.png"],
		["_tree_10", "e28-train/ground/tree.png"],
		["_tree_11", "e28-train/ground/tree.png"],
		["_tree_12", "e28-train/ground/tree.png"],
		["_tree", "e28-train/ground/tree.png"],
		["_tree", "e28-train/ground/tree.png"],
		["_tree", "e28-train/ground/tree.png"],
		["_tree_0", "e28-train/ground/tree.png"],
		["_tree_1", "e28-train/ground/tree.png"],
		["_tree_3", "e28-train/ground/tree.png"],
		["_tree_4", "e28-train/ground/tree.png"],
		["_tree_5", "e28-train/ground/tree.png"],
		["_tree_6", "e28-train/ground/tree.png"],
		["_tree_10", "e28-train/ground/tree.png"],
		["_tree_11", "e28-train/ground/tree.png"],
		["_tree_12", "e28-train/ground/tree.png"],
		["_tree_12_2", "e28-train/ground/tree.png"],
		["_tree_12_4", "e28-train/ground/tree.png"],
		["_tree", "e28-train/ground/tree.png"],
		["_tree", "e28-train/ground/tree.png"],
		["_tree", "e28-train/ground/tree.png"],
		["_tree_0", "e28-train/ground/tree.png"],
		["_tree", "e28-train/ground/tree.png"],
		["_tree", "e28-train/ground/tree.png"],
		["_tree", "e28-train/ground/tree.png"],
		["_tree_0", "e28-train/ground/tree.png"],
		["_tree", "e28-train/ground/tree.png"],
		["_tree", "e28-train/ground/tree.png"],
		["_tree", "e28-train/ground/tree.png"],
		["_btnSkip", "e28-train/skip_btn.png"],
		["_imgIcon", "e28-train/skip_icon.png"],
	],
	"Event28ResetLayer": [
		["_imgCharacter", "e28-train/character.png"],
		["_imgChar0", "emo_Dragon.png"],
		["_imgChar1", "emo_12.png"],
		["_callout0", "common_chat_speed.png"],
		["_callout1", "common_chat_speed.png"],
		["_imgBtn", "e28-train/button_receive.png"],
		["_imgCostIcon", "common_small_diamond.png"],
		["_imgGemBgr", "ui_pannel_capsule_small.png"],
		["_imgGem", "common_diamond.png"],
		["_imgTokenBgr", "ui_pannel_capsule_small.png"],
		["_imgToken", "atw_token.png"],
		["_imgTitleBanner", "e28-train/banner_event.png"],
	],
	"Event28ResultBuilding": [
		["_spriteImage", "e28-train/building/MuiCaMau.png"],
		["_imgCheck", "icon_check_01.png"],
		["_imgBgNormal", "e28-train/congras/slot_receive_gifts_011.png"],
		["_leftNormal", "e28-train/congras/slot_receive_gifts_012.png"],
		["_imgBgSpecial", "e28-train/congras/slot_receive_gifts_021.png"],
		["_leftSpecial", "e28-train/congras/slot_receive_gifts_022.png"],
		["_imgLight", "e28-train/FX_building.png"],
	],
	"Event28ResultPopup": [
		["_imgLight", "e28-train/congras/light_aura.png"],
		["_imgHeader", "e28-train/congras/banner_congratulations.png"],
		["_imgBtn", "e28-train/button_receive.png"],
		["_btnInventory", "btn_inventory.png"],
	],
	"Event28RewardBubble": [
		["_imgContentBg", "e28-train/popup_gif_building.png"],
		["_imgArrow", "e28-train/arrow_popup.png"],
	],
	"Event28TutorialPopup": [
		["_imgHeaderBanner", "e28-train/banner_event.png"],
		["_imgStep1Bg", "e28-train/guide/slot_info_tut.png"],
		["_imgCloverLarge", "e28-train/battery_item.png"],
		["_imgStep2Bg", "e28-train/guide/slot_info_tut.png"],
		["_imgArrowS1ToS2", "e28-train/guide/icon_arrow_tutorial.png"],
		["_imgTrainLarge", "e28-train/item_event.png"],
		["_imgStep3Bg", "e28-train/guide/slot_info_tut.png"],
		["_imgArrowS2ToS3", "e28-train/guide/icon_arrow_tutorial.png"],
		["_imgBuilding", "e28-train/building/MuiCaMau.png"],
		["_imgRewardsBubble", "e28-train/guide/popup_gif_tut.png"],
	],
	"Event28RankingButton": [
		["_btnRanking", "e28-train/ranking/battery_item_01.png"],
		["_imgReddotRanking", "common_reddot.png"],
		["_imgRankBg", "e28-train/ranking/light_behind_number.png"],
		["_imgRankStatus", "icon_rank_up_1.png"],
	],
	"Event28RankingMilestone": [
		["_imgMilestone", "event04_user_ml_1.png"],
		["_imgScoreBox", "event04_frame_token_2.png"],
		["Image_1", "e28_token.png"],
		["_imgAvatar", "event04_ava.png"],
		["_imgLine", "event04_line_1.png"],
	],
	"Event28RankingMilestoneMine": [
		["_imgMilestone", "event04_user_ml_2.png"],
		["_imgScoreBox", "event04_frame_token_3.png"],
		["Image_1", "e28_token.png"],
		["_imgAvatar", "event04_ava.png"],
		["_imgLine", "event04_line_2.png"],
	],
	"Event28RankingMilestoneTop1": [
		["_imgMilestone", "e28-train/ranking/rank_01.png"],
		["_imgScoreBox", "event04_frame_token_1.png"],
		["_imgToken", "e28_token.png"],
		["_imgAvatarFrame", "e28-train/ranking/Frame_ava_yellow.png"],
		["_imgRankBox", "e28-train/ranking/yellow_star_rank.png"],
	],
	"Event28RankingMilestoneTop2": [
		["_imgMilestone", "e28-train/ranking/rank_02.png"],
		["_imgScoreBox", "event04_frame_token_1.png"],
		["_imgToken", "e28_token.png"],
		["_imgAvatarFrame", "e28-train/ranking/Frame_ava_blue.png"],
		["_imgRankBox", "e28-train/ranking/blue_star_rank.png"],
	],
	"Event28RankingMilestoneTop3": [
		["_imgMilestone", "e28-train/ranking/rank_03.png"],
		["_imgScoreBox", "event04_frame_token_1.png"],
		["_imgToken", "e28_token.png"],
		["_imgAvatarFrame", "e28-train/ranking/Frame_ava_green.png"],
		["_imgRankBox", "e28-train/ranking/green_star_rank.png"],
	],
	"Event28RankingPopup": [
		["_imgPopup", "e28-train/ranking/BG_rank.png"],
		["_btnClose", "common_btn_close.png"],
		["_imgClaim", "e28-train/ranking/button_rank.png"],
	],
}


static func apply(node: BaseNode, layout: String) -> void:
	var pairs: Array = TEXTURES.get(layout, [])
	if pairs.is_empty() or not node._rootNode:
		return
	var byName := {}
	for c in node._rootNode.find_children("*", "", true, false):
		if c.owner != node._rootNode:  # nodes of nested layouts get their own apply
			continue
		var nm := String(c.name)
		if not byName.has(nm):
			byName[nm] = []
		byName[nm].append(c)
	var used := {}
	for p in pairs:
		var list: Array = byName.get(p[0], [])
		var k: int = used.get(p[0], 0)
		used[p[0]] = k + 1
		if k >= list.size():
			continue
		var tex := ResMgr.getTexture(p[1])
		var n: Node = list[k]
		if tex == null:
			continue
		if n is CanvasItem:  # the converter hides the nodes it found no texture for
			(n as CanvasItem).self_modulate.a = 1
		if n is BaseButton and not n is TextureButton:  # ccui.Button: UIUtils.loadButtonTextures
			UIUtils.loadButtonTextures(n, p[1], p[1], p[1])
			continue
		if n is Sprite2D:
			(n as Sprite2D).texture = tex
		elif n is TextureRect:
			(n as TextureRect).texture = tex
		elif n is NinePatchRect:
			(n as NinePatchRect).texture = tex
		elif n is TextureButton:
			(n as TextureButton).texture_normal = tex
