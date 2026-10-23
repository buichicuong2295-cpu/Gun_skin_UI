## NocIndexRankingRewardsPopup — ported from src/game/mini-game/menu/nocindex/view/ranking/NocIndexRankingRewardsPopup.js
## (layout Ccs.NocIndexRankingRewardsPopup) Daily ranking reward result: my avatar + name, the rank (art for top 1-3),
## the rewards; closing flies them to the header (and calls back: blind boxes).
class_name NocIndexRankingRewardsPopup
extends NocIndexPopup

const SCENE_NAME := "NocIndexRankingRewardsPopup"
const Z_ORDER := 1020  # JS 10020: above NocIndexOfferPopup (1002), under NocIndexConfirmPopup (1030)
const REWARD_CELL_SIZE := Vector2(90, 90)
const REWARD_CELL_GAP := 110.0
const COLLECT_STAGGER := 0.05

var _rewardCells: Array = []
var _collectPlayed := false
var _avatar: Avatar = null


static func create() -> NocIndexRankingRewardsPopup:
	var p := NocIndexRankingRewardsPopup.new()
	p.syncAllChild(Ccs.NocIndexRankingRewardsPopup)
	p._initPopup(210)
	NocIndexUi.pressable(p.ui("_layoutClaim"), p.hidePopup)
	NocIndexUi.pressable(p.ui("_layoutTouch"), p.hidePopup)
	(p.ui("_txtClaimGift") as Label).text = Localization.text("txt_claim").to_upper()
	return p


func setInfo(rewards: Array, rank: int) -> void:
	var me := LobbyModule.getInstance().getMyUserInfo()
	var img: Control = ui("_avatar")  # the JS `_avatar` is the layout image: the avatar goes in it
	if not _avatar:
		_avatar = Avatar.create("", Avatar.AVATAR_TYPE_CIRCLE)
		_avatar.position = img.size * 0.5
		_avatar.adaptWithSize(img.size.x, img.size.y)
		img.add_child(_avatar)
	_avatar.updateAvatar(str(me.get("avatar", "")))
	(ui("_txtUserName") as Label).text = str(me.get("userName", ""))
	_renderRank(rank)
	_renderRewards(rewards)


## top 1-3: the number art; else the number text
func _renderRank(rank: int) -> void:
	var useImg := rank >= 1 and rank <= 3
	(ui("_imgTop") as Control).visible = useImg
	if useImg:
		UIUtils.loadTexture(ui("_imgTop"), "other/txt_%d.png" % rank)
	var txt: Label = ui("_txtRank")
	txt.visible = not useImg
	if not useImg:
		txt.text = str(rank)


func _renderRewards(rewards: Array) -> void:
	for c in _rewardCells:
		if is_instance_valid(c):
			c.queue_free()
	_rewardCells = []
	for r in rewards:
		var cell := ItemCell.create()
		cell.setID(r.getID())
		cell.setAmount(r.getAmount())
		cell.setItemSize(REWARD_CELL_SIZE)
		cell.setItemTouched(false)
		(ui("_nodeRewards") as Control).add_child(cell)
		_rewardCells.append(cell)
	_syncRewardAmountFontSize()
	EventUiUtils.layoutHorizontal(_rewardCells, Vector2.ZERO, REWARD_CELL_GAP)


func _syncRewardAmountFontSize() -> void:
	var labels := []
	var smallest := 0
	for c in _rewardCells:
		var l: Label = c.getTxtAmount()
		if not l:
			continue
		TextUtils.fitTextWidth(l, REWARD_CELL_SIZE.x * 0.87)
		var fs := Utility._settings(l).font_size
		smallest = fs if smallest == 0 else mini(smallest, fs)
		labels.append(l)
	for l in labels:
		Utility._settings(l).font_size = smallest


func showPopup(parent: Node = null) -> void:
	_showIn(SCENE_NAME, Z_ORDER, parent if parent else NocIndexConfirmPopup.getPopupParent())


## each reward flies from its cell to the header, staggered
func hidePopup() -> void:
	if not _collectPlayed:
		_collectPlayed = true
		var scene = NocIndexManager.getInstance().getScene()
		for i in _rewardCells.size():
			var cell: ItemCell = _rewardCells[i]
			if is_instance_valid(cell) and scene:
				scene.playRewardItemCollect(cell._id, cell._amount, GameUtils.getWorldPosition(cell), i * COLLECT_STAGGER)
	super()
