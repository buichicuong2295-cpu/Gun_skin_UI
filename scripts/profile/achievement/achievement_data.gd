## AchievementData — ported from src/game/profile/achievement/data/AchievementData.js (+ AchievementItemData.js,
## AchievementMilestone.js, AchievementConstant.js): achievements with milestones (gem + achievement points), the
## grand achievement (type -1, the chest), unlock level / days.
class_name AchievementData
extends RefCounted

const CATCH_FISH := 1
const REACH_LEVEL := 2
const GOLD_WIN_MINIGAME := 3
const GOLD_CATCH_FISH := 4
const LOGIN := 5
const GRAND := -1

const MINIGAME_BAU_CUA := 2
const MINIGAME_LAT_CA := 3
const MINIGAME_BINGO := 5

const STATE_DOING := 0
const STATE_FINISH := 1
const STATE_CLAIMED := 2

const CLAIM_SUCCESS := 0
const CLAIM_DUPLICATE := 1
const CLAIM_FAILED := 2
const CLAIM_SUCCESS_ALL := 3

static var _instance: AchievementData = null

var achievements: Array = []  # Item
var enable := false
var isAchievementUnlocked := false
var achievementUnlockAtLevel := 0
var remainTimeToUnlock := 0


static func getInstance() -> AchievementData:
	if _instance == null:
		_instance = AchievementData.new()
	return _instance


func setAchievements(list: Array) -> void:
	achievements = list


func getAchievementById(id: int) -> Item:
	for a in achievements:
		if a.id == id:
			return a
	return null


func getAchievementGrand() -> Item:
	for a in achievements:
		if a.achievementType == GRAND:
			return a
	return null


func hasRedDot() -> bool:
	return hasReward()


func hasReward() -> bool:
	for a in achievements:
		if a.canClaimMilestone():
			return true
	return false


func isEnable() -> bool: return enable
func setEnable(v: bool) -> void: enable = v


func clear() -> void:
	enable = false
	achievements = []


func isUnlocked() -> bool: return isAchievementUnlocked
func getUnlockLevel() -> int: return achievementUnlockAtLevel
func getUnlockRemainTime() -> int: return remainTimeToUnlock


class Milestone extends RefCounted:
	var requiredAccumulate := 0.0
	var giftTicket := 0
	var achievementPoint := 0
	var state := AchievementData.STATE_DOING

	func claim() -> void: state = AchievementData.STATE_CLAIMED
	func isClaimed() -> bool: return state == AchievementData.STATE_CLAIMED
	func finish() -> void: state = AchievementData.STATE_FINISH
	func isFinished() -> bool: return state == AchievementData.STATE_FINISH


class Item extends RefCounted:
	var id := 0
	var achievementType := 0
	var param := 0
	var milestones: Array = []  # Milestone
	var claimedMilestone := 0
	var finishedMilestone := 0
	var currentAccumulate := 0.0

	func getCurrentMilestone() -> Milestone:
		return milestones[mini(claimedMilestone, milestones.size() - 1)]

	## JS compares with finishedMilestone.length (undefined): always finishedMilestone - 1
	func getFinishedMilestone() -> Milestone:
		return milestones[clampi(finishedMilestone - 1, 0, milestones.size() - 1)]

	func isClaimAllMilestone() -> bool:
		return claimedMilestone == milestones.size()

	func canClaimMilestone() -> bool:
		return claimedMilestone < finishedMilestone

	func inLastMilestone() -> bool:
		return claimedMilestone == milestones.size() - 1

	func updateData(claimed: int, finished: int, current: float) -> void:
		claimedMilestone = claimed
		finishedMilestone = finished
		currentAccumulate = current
		for j in mini(finished, milestones.size()):
			milestones[j].finish()
		for j in mini(claimed, milestones.size()):
			milestones[j].claim()

	func getPercentProgress() -> float:
		var req := getCurrentMilestone().requiredAccumulate
		return currentAccumulate / req * 100.0 if req > 0 else 0.0

	func getDescription() -> String:
		return _describe(getCurrentMilestone().requiredAccumulate)

	func getFinishedDescription() -> String:
		return _describe(getFinishedMilestone().requiredAccumulate)

	func getFinishedAccumulate() -> float:
		return getFinishedMilestone().requiredAccumulate

	## getSprite: the achievement icon on quest_n_icon_base.png (fit in 95 % of it); the notification card's left
	## picture (NotificationLayer.notifyAchievementComplete). null without the base frame.
	func getSprite() -> Control:
		var baseTex := ResMgr.getFrame("quest_n_icon_base.png")
		if baseTex == null:
			return null
		var sprite := TextureRect.new()
		sprite.name = "AchievementSprite"
		sprite.texture = baseTex
		sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sprite.size = baseTex.get_size()
		var iconTex := ResMgr.getFrame(getIcon())
		if iconTex:
			var icon := TextureRect.new()
			icon.name = "icon"
			icon.texture = iconTex
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var isz := iconTex.get_size()
			icon.size = isz
			icon.pivot_offset = isz * 0.5
			icon.position = (sprite.size - isz) * 0.5
			icon.scale = Vector2.ONE * minf(sprite.size.x * 0.95 / isz.x, sprite.size.y * 0.95 / isz.y)
			sprite.add_child(icon)
		return sprite

	func _describe(requiredAccumulate: float) -> String:
		var required := _numberWithDot(requiredAccumulate)
		match achievementType:
			AchievementData.CATCH_FISH:
				var fishName := Localization.text("fish_name_%d" % param)
				if GC.DEFAULT_LANGUAGE == LangsConfig.SA:
					return fishName + " " + Localization.text("TXT_CATCH_FISH").replace("%s", required)
				return Localization.text("TXT_CATCH_FISH").replace("%s", required + " " + fishName)
			AchievementData.REACH_LEVEL:
				return Localization.text("txt_reach_level").replace("@level@", required)
			AchievementData.GOLD_WIN_MINIGAME:
				return Localization.text("txt_gold_win_minigame").replace("@ru_gold_unit@", required).replace("@num@", required) \
					.replace("@minigame@", Localization.text(getTextMinigameByType()))
			AchievementData.GOLD_CATCH_FISH:
				return Localization.text("txt_gold_catch_fish").replace("@ru_gold_unit@", required).replace("@num@", required)
			AchievementData.LOGIN:
				return Localization.text("txt_achievement_login")
		return ""

	## meow.utils.numberToStringWithDot: 1234567 -> 1.234.567
	static func _numberWithDot(v: float) -> String:
		return MeowUtils.numberToStringWithComma(v).replace(",", ".")

	func getIcon() -> String:
		match achievementType:
			AchievementData.CATCH_FISH:
				return getIconFishById()
			AchievementData.REACH_LEVEL:
				return "LvUP.png"
			AchievementData.GOLD_WIN_MINIGAME:
				return getIconMinigameByType()
			AchievementData.GOLD_CATCH_FISH:
				return "icon_coin_pile.png"
			AchievementData.LOGIN:
				return "icon_calendar.png"
		return "achieve_icon.png"

	func getIconFishById() -> String:
		var FT := RoomConstants.FishType
		var m := {FT.FISH_NEMO: "quest_n_canemo_ico.png", FT.FISH_CAXANH: "quest_n_cacoc_ico.png",
			FT.FISH_CABACHTUOC: "quest_n_cabachtuot_ico.png", FT.FISH_CACHIM: "quest_n_cachim_ico.png",
			FT.FISH_CADENLONG: "quest_n_calongden_ico.png", FT.FISH_CAXANHDAI: "quest_n_caxanhdai_ico.png",
			FT.FISH_RUA: "quest_n_carua_ico.png", FT.FISH_STARFISH: "quest_n_casao_ico.png",
			FT.FISH_CAXANHTENLUA: "quest_n_caxanhtenlua_ico.png", FT.FISH_CADUOI: "quest_n_caduoi_ico.png",
			FT.FISH_TIENCADO: "quest_n_tiencado_ico.png", FT.FISH_TIENCAHONG: "quest_n_tiencahong_ico.png",
			FT.FISH_TIENCAHOCSINH: "quest_n_tiencahocsinh_ico.png", FT.FISH_CADENPIN: "quest_n_cadenpin_ico.png",
			FT.FISH_TIENCAVANG: "quest_n_tiencavang_ico.png", FT.FISH_CATHANTAI: "quest_n_cathantai.png",
			FT.FISH_COC: "quest_icon_frog.png", FT.FISH_GA: "quest_icon_phoenix.png", FT.FISH_FOX: "quest_n_fox.png",
			FT.DRAGON: "quest_n_dragon.png", FT.JACKPOT: "quest_n_jackbot.png"}
		return m.get(param, "")

	func getIconMinigameByType() -> String:
		match param:
			AchievementData.MINIGAME_LAT_CA:
				return "IconFishFlip.png"
			AchievementData.MINIGAME_BAU_CUA:
				return "quest_icon_bc.png"
			AchievementData.MINIGAME_BINGO:
				return "personal_record_icon_3.png"
		return ""

	func getTextMinigameByType() -> String:
		match param:
			AchievementData.MINIGAME_LAT_CA:
				return "name_feature_fish_flip"
			AchievementData.MINIGAME_BAU_CUA:
				return "name_feature_bc_gold"
			AchievementData.MINIGAME_BINGO:
				return "name_feature_bingo"
		return ""
