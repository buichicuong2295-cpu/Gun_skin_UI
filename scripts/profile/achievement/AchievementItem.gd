## AchievementItem — ported from src/game/profile/achievement/view/AchievementItem.js
## (layout Res.PROFILE_ACHIEVEMENT_ITEM_CCS, 480×130): icon, description, progress, gem + achievement point rewards,
## state (doing / finish = claim / claimed). Finished: claim (all); doing: go where it is done.
## The node's origin is the row centre.
## TODO(GĐ3): mini-game shortcuts (Bingo / Bầu Cua / Lật Cá goToMinigame).
class_name AchievementItem
extends BaseNode

const SIZE := Vector2(480, 130)

var _id := 0
var _state := -1
var _achievement: AchievementData.Item = null
var _isClaiming := false
var _delegate = null


func _init(id: int = 0) -> void:
	super()
	syncAllChild(Res.PROFILE_ACHIEVEMENT_ITEM_CCS)
	custom_minimum_size = SIZE
	_id = id
	for n in ["_labelReward1", "_labelReward2", "_labelProcess"]:
		var t = ui(n)
		if t is Label:
			Utility._settings(t).font = Utility.getNumberFont()
	Utility.reloadImageTexture(ui("_imgReceived"), "DaNhan.png")
	(ui("_btnItem") as Control).mouse_filter = Control.MOUSE_FILTER_PASS
	updateItem()


func _ready() -> void:
	EventBus.addListenerToNode(self, CustomEvent.ACHIEVEMENT_CLAIMING_MILESTONE, func(_v): _isClaiming = true)
	EventBus.addListenerToNode(self, CustomEvent.ACHIEVEMENT_CLAIM_MILESTONE_WITH_ID, _onAchievementClaim)


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btnItem"):
		_onBtnClicked()


func setDelegate(d) -> void:
	_delegate = d


func updateItem() -> void:
	_achievement = AchievementData.getInstance().getAchievementById(_id)
	if _achievement == null or _achievement.milestones.is_empty():
		return
	var m := _achievement.getCurrentMilestone()
	var icon := _achievement.getIcon()
	reloadImg(ui("_imgAchieve"), icon, ui("_imgBgAchieve"), 0 if icon.begins_with("quest_") else 10)
	var desc: Control = ui("_labelDescription")
	InventoryItemUI._setText(desc, _achievement.getDescription())
	if desc is Label:
		# meow.cc.adjustFontSizeWithArea(label, 200 x 72): wrapped in that area, font shrunk until it fits
		(desc as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		(desc as Label).clip_text = false
		desc.size = Vector2(200, 72)
		TextUtils.adjustFontSizeWithArea(desc, Vector2(200, 72))
		if GC.DEFAULT_LANGUAGE == LangsConfig.SA:
			(desc as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	setState(m.state)
	InventoryItemUI._setText(ui("_labelProcess"), MeowUtils.formatNumber(_achievement.currentAccumulate) + "/" + MeowUtils.formatNumber(m.requiredAccumulate))
	var progress := minf(_achievement.currentAccumulate / m.requiredAccumulate * 100.0, 100.0) if m.requiredAccumulate > 0 else 0.0
	(ui("_progressBar") as Range).value = progress
	InventoryItemUI._setText(ui("_labelReward1"), MeowUtils.formatNumber(m.giftTicket, 4, true))
	InventoryItemUI._setText(ui("_labelReward2"), MeowUtils.formatNumber(m.achievementPoint, 4, true))
	_isClaiming = false


## frame size, shrunk (never grown) to fit the container minus the margin
func reloadImg(widget: Control, file: String, container, margin: float) -> void:
	if file == "":
		return
	Utility.reloadImageTexture(widget, file)
	var cs: Vector2 = container.size if container is Control else container
	if widget.size.x <= 0 or widget.size.y <= 0:
		return
	var s := minf((cs.x - margin) / widget.size.x, (cs.y - margin) / widget.size.y)
	if s < 1.0:
		widget.pivot_offset = widget.size * 0.5
		widget.scale = Vector2(s, s)


func setState(state: int) -> void:
	_state = state
	var r := getItemStateTexture(state)
	UIUtils.loadButtonTextures(ui("_btnItem"), r["btn"], r["btn"], r["btn"])
	UIUtils.loadTexture(ui("_imgBgProgressBar"), r["bar"])
	ui("_progressBar").visible = r.get("barVisible", true)
	reloadImg(ui("_imgState"), r["state"], Vector2(30, 30), 0)
	UIUtils.loadTexture(ui("_imgVLine"), r["line"])
	ui("_imgForeground").visible = r["received"]
	ui("_imgReceived").visible = r["received"]


static func getItemStateTexture(state: int) -> Dictionary:
	match state:
		AchievementData.STATE_FINISH:
			return {"btn": "box_green.png", "state": "giftbox_green.png", "barVisible": false, "bar": "progress_bar_03.png",
				"line": "vline_green.png", "received": false}
		AchievementData.STATE_CLAIMED:
			return {"btn": "box_green.png", "state": "giftbox_green.png", "bar": "progress_bar_03.png",
				"line": "vline_green.png", "received": true}
	return {"btn": "box_blue.png", "state": "arrow_blue.png", "barVisible": true, "bar": "bg_progress_bar_01.png",
		"line": "vline_blue.png", "received": false}


func _onBtnClicked() -> void:
	if _state == AchievementData.STATE_CLAIMED or _achievement == null:
		return
	if _state == AchievementData.STATE_FINISH:
		if _isClaiming:
			return
		EventBus.dispatchCustomEvent(CustomEvent.ACHIEVEMENT_CLAIMING_MILESTONE)
		AchievementNetworkHandler.getInstance().sendAchievementClaimRequest(-1)
		return
	match _achievement.achievementType:
		AchievementData.CATCH_FISH, AchievementData.REACH_LEVEL, AchievementData.GOLD_CATCH_FISH:
			QuestUtils.checkAndJoinRoom()
		AchievementData.GOLD_WIN_MINIGAME:  # the mini-game of the achievement (param)
			match _achievement.param:
				AchievementData.MINIGAME_BINGO:
					BingoManager.getInstance().goToMinigame()
				AchievementData.MINIGAME_BAU_CUA:
					BCModule.getInstance().goToMinigame(BCUtils.BC_MODE.GOLD)
				AchievementData.MINIGAME_LAT_CA:
					LatCaModule.getInstance().goToMinigame()


## the claimed rewards fly from the row to their destination (delegate.getClaimGiftPos)
func _onAchievementClaim(data) -> void:
	if not (data is Dictionary) or data.get("id") != _id:
		return
	var parent := get_tree().current_scene
	for gift in data.get("items", []):
		var itemId: int = gift.getID()
		var amount: float = gift.getAmount()
		var toPos: Vector2 = _delegate.getClaimGiftPos(itemId) if _delegate else Vector2.ZERO
		var fromPos := GameUtils.getWorldPosition(ui("_btnItem"))
		ActionUtils.collectItems(parent, "", GameUtils.getAnimFrames(itemId), GameUtils._getItemAmountForCollectingAmin(itemId, amount),
			fromPos, toPos, Callable(), 1.0, Vector2(80, 80), Vector2(80, 80), Callable(), Callable(), 0.0, 10)
