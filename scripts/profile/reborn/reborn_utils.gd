## RebornUtils — ported from src/game/profile/reborn/RebornUtils.js (+ RebornConstant.js): rank names / images of a
## reborn level (one rank every RANGE_LEVEL levels), digit images, Mini_ prefix of the small armorial.
class_name RebornUtils
extends RefCounted

const LEVEL_UNLOCK := 3000
const RANGE_LEVEL := 5
const ICON := "Mini_Iron.png"
const IMGS_NAME := ["Iron", "Bronze", "Silver", "Gold", "Platinum", "Crystal", "Ruby", "Diamond", "Elite", "Master",
	"Grandmaster", "SuperMaster", "Challenger", "SuperChallenger", "SuperStar", "Champion", "Legend", "Suzerain",
	"Immortal", "Eternal", "Mythology", "Wuxia_1", "Wuxia_2", "Wuxia_3", "Wuxia_4", "Wuxia_5", "Wuxia_6", "Wuxia_7",
	"Wuxia_8", "Wuxia_9", "Wuxia_10", "Wuxia_11", "Wuxia_12", "Wuxia_13", "Wuxia_14", "Wuxia_15", "Wuxia_16",
	"Wuxia_17", "Wuxia_18", "Wuxia_19", "Wuxia_20"]

## RebornArmorial.TYPE
const TYPE_NORMAL := 0
const TYPE_MINI := 1


## rank title (txt_signification_N), followed by the level unless ignoreLevel
static func getRebornName(level: int, ignoreLevel: bool = false) -> String:
	if level <= 0:
		return ""
	var subLevel := mini(level, IMGS_NAME.size() * RANGE_LEVEL)
	var title := Localization.text("txt_signification_%d" % ((subLevel - 1) / RANGE_LEVEL + 1))
	return title if ignoreLevel else title + " " + str(level)


static func getRebornImage(level: int) -> String:
	level = clampi(level, 0, IMGS_NAME.size() * RANGE_LEVEL)
	if level == 0:
		return ICON
	return IMGS_NAME[(level - 1) / RANGE_LEVEL] + ".png"


static func getRebornRank(level: int) -> String:
	level = clampi(level, 0, IMGS_NAME.size() * RANGE_LEVEL)
	# JS: IMGS_NAME[-1] is undefined for level 0
	return IMGS_NAME[(level - 1) / RANGE_LEVEL] if level > 0 else ""


## the digit set used by a rank (several ranks share one)
static func getRebornNumberImage(level: int) -> String:
	var img := getRebornRank(level)
	match img:
		"Crystal", "Champion", "Suzerain", "Wuxia_1", "Wuxia_8":
			return "Diamond"
		"SuperChallenger", "SuperStar", "Immortal", "Wuxia_5", "Wuxia_6", "Wuxia_9", "Wuxia_10", "Wuxia_11", "Wuxia_12", \
				"Wuxia_13", "Wuxia_14", "Wuxia_15", "Wuxia_16", "Wuxia_17", "Wuxia_18", "Wuxia_19", "Wuxia_20":
			return "Gold"
		"Legend", "Mythology":
			return "Elite"
		"Wuxia_2":
			return "SuperMaster"
		"Wuxia_3", "Wuxia_7":
			return "Master"
		"Wuxia_4":
			return "Challenger"
	return img


static func getPostFixArmorial(type: int) -> String:
	return "Mini_" if type == TYPE_MINI else ""
