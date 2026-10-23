## ItemUtils — ported subset of src/game/item/ItemUtils.js
## TODO(GĐ3): fish skin configs (getCurrentFishSkinConfig) — default icons only for now.
class_name ItemUtils
extends RefCounted

const FT := RoomConstants.FishType
## ItemConstants.ITEM_ID currencies
const ITEM_ID_EXP := -1
const ITEM_ID_GOLD := -2
const ITEM_ID_GEM := -3
const ITEM_ID_MEDAL := -4
## ItemsManager config source (FILE_NAME.ITEMS_CONFIG_JSON)
const ITEMS_CONFIG := "res://assets/common/config/common/items_config.json"

static var _itemIcons: Dictionary = {}  # item id -> icon (ItemsManager.getItemConfig(id).getIcon())


## ItemUtils.getItemImage(id)
static func getItemImage(id: int) -> String:
	if _itemIcons.is_empty():
		var f := FileAccess.open(ITEMS_CONFIG, FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text()) if f else null
		if d is Dictionary:
			for it in d.get("items", []):
				_itemIcons[int(it["id"])] = str(it.get("icon", ""))
	return _itemIcons.get(id, "icon_cup_c1.png")


## ItemUtils.getItemImageSmall(id): the small icon of the common items, else getItemImage
static func getItemImageSmall(id: int) -> String:
	var I := ItemConstants.ITEM_ID
	match id:
		I.RANKING_POINT: return "common_small_exp.png"
		I.GOLD: return "common_small_gold.png"
		I.GEM: return "common_small_diamond.png"
		I.MEDAL, I.DEFROST, I.X2EXP: return "icon_medal_small.png"
		I.TRACKER: return "icon_tracker_small.png"
		I.SPEED_UP: return "icon_speedup_small.png"
		I.FREEZE: return "icon_freeze_small.png"
		I.SHIELD: return "icon_shield_small.png"
		I.BUFF_25: return "daily_promo_25.png"
		I.BUFF_50: return "daily_promo_50.png"
		I.BUFF_100: return "daily_promo_100.png"
		I.BLIND_BOX_WHITE: return "blind_box_white_small.png"
		I.BLIND_BOX_GREEN: return "blind_box_green_small.png"
		I.BLIND_BOX_WINGS_WHITE: return "blind_box_white_wings_small.png"
		I.BLIND_BOX_GEM_WHITE: return "blind_box_white_gem_small.png"
		I.BLIND_BOX_HUD_WHITE: return "blind_box_white_hud_small.png"
		I.BLIND_BOX_BULLET_WHITE: return "blind_box_white_bullet_small.png"
		I.BLIND_BOX_FISH_SKIN: return "blind_box_fish_skin_small.png"
		I.BLIND_BOX_AQUARIUM: return "blind_box_aquarium_small.png"
		I.BLIND_BOX_GUN_SKIN_FRAGMENT: return "blind_box_piece_small.png"
	return getItemImage(id)


## ItemUtils.getIconLuckyStar(fishId): fish icon frame
static func getIconLuckyStar(id: int) -> String:
	match id:
		FT.FISH_NEMO:
			return "nemo_0_icon.png"
		FT.GUPPY:
			return "guppy_0_icon.png"
		FT.FISH_CAXANH:
			return "canoc_0_icon.png"
		FT.GOLDFISH:
			return "goldfish_0_icon.png"
		FT.KOI_FISH:
			return "koifish_0_icon.png"
		FT.FISH_CABACHTUOC:
			return "muc_0_icon.png"
		FT.SWORDFISH:
			return "swordfish_0_icon.png"
		FT.HERMIT_CRAB:
			return "HermitCrab_0_icon.png"
		FT.JELLY_FISH:
			return "JellyFish_0_icon.png"
		FT.SEA_HORSE:
			return "Seahorse_0_icon.png"
		FT.FISH_CACHIM:
			return "cachim_0_icon.png"
		FT.FISH_CADENLONG:
			return "cadenlong_0_icon.png"
		FT.FISH_CAXANHDAI:
			return "caxanhdai_0_icon.png"
		FT.FISH_CAXANHTENLUA:
			return "caxanhtenlua_0_icon.png"
		FT.FISH_RUA:
			return "rua_0_icon.png"
		FT.FISH_CADUOI:
			return "caduoi_0_icon.png"
		FT.FISH_STARFISH:
			return "saobien_0_icon.png"
		FT.FISH_TIENCADO:
			return "tiencado_0_icon.png"
		FT.FISH_TIENCAHOCSINH:
			return "tiencahocsinh_0_icon.png"
		FT.FISH_TIENCAHONG:
			return "tiencahong_0_icon.png"
		FT.BUSINESS_MERMAID:
			return "business_mermaid_0_icon.png"
		FT.SAILOR_MERMAID:
			return "sailor_mermaid_0_icon.png"
		FT.SHARK_MERMAID:
			return "shark_mermaid_0_icon.png"
		FT.SEA_DOG:
			return "seadog_0_icon.png"
		FT.FISH_CADENPIN:
			return "Icon_CDP.png"
		FT.FISH_TIENCAVANG:
			return "Icon_TCV.png"
		FT.FISH_CATHANTAI:
			return "Icon_CTT.png"
		FT.FISH_COC:
			return "Icon_Coc.png"
		FT.FISH_GA:
			return "Icon_PH.png"
		FT.FISH_FOX:
			return "Icon_Fox.png"
		FT.DRAGON:
			return "Icon_Dragon.png"  # gc.isin() (Snake skin) not ported
		FT.JACKPOT:
			# the jackpot skin of the room (5d85cafd92): dragon palace / VIP (lion) / VIP royal (turtle), else the crab
			var curScreenId := ScreenMgr.getCurScreenId()
			if curScreenId == ScreenMgr.SCREEN_ID.ROOM_DRAGON_PALACE:
				return "Icon_DragonJackpot.png"
			if curScreenId == ScreenMgr.SCREEN_ID.ROOM_VIP:
				return "Icon_LionJackpot.png"
			if curScreenId == ScreenMgr.SCREEN_ID.ROOM_VIP_ROYAL:
				return "Icon_TurtleJackpot.png"
			return "icon_crab.png"
		FT.MINI_JACKPOT:
			return "icon_croc.png"
		FT.THUNDER_CAT:
			return "Icon_ThunderCat_2.png"
		FT.LION:
			return "Icon_Lion.png"
		FT.PIRANHA:
			return "Icon_Piranha.png"
		FT.FESTIVAL_FISH:
			return "Icon_TCF.png"
		FT.WHEEL_BOSS:
			return "icon_wheel_boss.png"
		FT.OCTOPUS_MERMAID:
			return "Icon_OctopusMermaid.png"
		FT.DRAGON_MERMAID:
			return "Icon_DragonMermaid.png"
		FT.ELECTRIC_EEL:
			return "Icon_ElectricEel.png"
		FT.GOLDEN_CARP:
			return "Icon_GoldenCarp.png"
		FT.AXOLOTL:
			return "icon_axolotl.png"
		FT.OTTER:
			return "icon_otter.png"
		FT.RED_DRAGON:
			return "icon_red_dragon.png"
		FT.BLUE_DRAGON:
			return "icon_blue_dragon.png"
		FT.BROWN_DRAGON:
			return "icon_brown_dragon.png"
		FT.GREEN_DRAGON:
			return "icon_green_dragon.png"
		FT.IRON_DRAGON:
			return "icon_iron_dragon.png"
		FT.FAIRY_DRAGON:
			return "icon_fairy_dragon.png"
		FT.THUNDER_DRAGON:
			return "icon_thunder_dragon.png"
		FT.LIGHT_DRAGON:
			return "icon_light_dragon.png"
		FT.DARK_DRAGON:
			return "icon_dark_dragon.png"
		FT.WHALE:
			return "icon_whale.png"
		FT.KING_DRAGON:
			return "Icon_KingDragon.png"
		FT.METAL_DRAGON:
			return "Icon_MetalDragon.png"
		FT.WOOD_DRAGON:
			return "Icon_WoodDragon.png"
		FT.WATER_DRAGON:
			return "Icon_WaterDragon.png"
		FT.FIRE_DRAGON:
			return "Icon_FireDragon.png"
		FT.EARTH_DRAGON:
			return "Icon_EarthDragon.png"
		FT.FIVE_ELEMENTS_DRAGON:
			return "Icon_FEDs.png"
		FT.HORSE_GREEN:
			return "icon_horse_green.png"
		FT.HORSE_BROWN:
			return "icon_horse_brown.png"
		FT.HORSE_PURPLE:
			return "icon_horse_purple.png"
		FT.HORSE_EARTH:
			return "icon_horse_earth.png"
		FT.HORSE_FIRE:
			return "icon_horse_fire.png"
		FT.HORSE_MOUNTAIN:
			return "icon_horse_mountain.png"
		FT.UNICORN_BUTTERFLY:
			return "icon_unicorn_butterfly.png"
		FT.UNICORN_FAIRY:
			return "icon_unicorn_fairy.png"
		FT.UNICORN_DRAGON:
			return "icon_unicorn_dragon.png"
		FT.MERMAID_UNICORN:
			return "icon_mermaid_unicorn.png"
		FT.PEGASUS_WHITE:
			return "icon_pegasus_1.png"
		FT.PEGASUS_SKY:
			return "icon_pegasus_2.png"
		FT.PEGASUS_DIVINE:
			return "icon_pegasus_3.png"
		FT.MEGALOT:
			return "icon_megalot.png"
	return ""


## ItemUtils.getIconBox / hasIconBox / getName (the item config's)
static func getIconBox(id: int) -> String:
	var c := ItemsManager.getInstance().getItemConfig(id)
	return c.getIconBox() if c else ""


static func hasIconBox(id: int) -> bool:
	return getIconBox(id) != ""


static func getName(id: int) -> String:
	var c := ItemsManager.getInstance().getItemConfig(id)
	return c.getName() if c else ""
