## EndlessBossAscensionMilestonePopup — ported from src/game/endless-boss/view/home/EndlessBossAscensionMilestonePopup.js
## (+ PopupBehavior; layout Ccs.EndlessBossAscensionMilestonePopup) The "Phá đảo" popup of an ascension chest
## milestone: the chest opens (timeline chestOpen) on the star particles, the gifts show (tap = hint). The server
## granted them already: "Claim" only closes. Closed only by "Claim" / the back key (no tap outside).
class_name EndlessBossAscensionMilestonePopup
extends PopupBehavior

const REWARD_CELL_WIDTH := 90.0

var _gridViewRewards: GridView = null
var _hintDelegate: ItemHintDelegate = null
## called once the hide animation is done (the close callback runs when it starts)
var _hideDoneCallback: Callable = Callable()
var _particleStar: CCParticleSystem = null


static func create() -> EndlessBossAscensionMilestonePopup:
	var p := EndlessBossAscensionMilestonePopup.new()
	p.syncAllChild(Ccs.EndlessBossAscensionMilestonePopup)
	p._initPopup()
	# _closeOnTouch: nothing (only the claim button / the back key close it; a tap shows the gift hints)
	for c in p._bgr.gui_input.get_connections():
		p._bgr.gui_input.disconnect(c["callable"])
	p._gridViewRewards = GridView.create(5)
	p._gridViewRewards.setMargin(15)
	(p.ui("_nodeRewardsGrid") as Control).add_child(p._gridViewRewards)
	# only "Màn" of "Màn {scenario}": the number is in _txtBadge
	(p.ui("_txtBadgeTitle") as Label).text = Localization.text("txt_endless_boss_scenario").replace("{scenario}", "").strip_edges()
	p._hintDelegate = ItemHintDelegate.new(p)
	p._addParticle()
	p._resetChestOpen()
	GameUtils.initPressableWidget(p.ui("_imgBtnClaim"), p._onBtnCloseClicked)
	return p


## parent: the boss layer; loop / map: the milestone; rewards: ItemGiftData[]
static func showPopup(parent: Node, loop: int, map: int, rewards: Array) -> EndlessBossAscensionMilestonePopup:
	var p := create()
	PopupManager.showLayer(p, "EndlessBossAscensionMilestonePopup", parent)
	p.setData(loop, map, rewards)
	return p


func ovr_rootNode() -> Control:
	return ui("_root")


## cc.ParticleSystem(res.endless_boss_star_plist), additive (src SRC_ALPHA, dst ONE), running from the start
func _addParticle() -> void:
	var holder: Control = ui("_particleStar")
	_particleStar = CCParticleSystem.create(Res.endless_boss_star_plist)
	if _particleStar == null:
		return
	_particleStar.setPositionType(2)
	_particleStar.blendDst = 1
	_particleStar._updateBlend()
	holder.add_child(_particleStar)


func _resetChestOpen() -> void:
	if _action and _action.has_animation("chestOpen"):
		_action.play("chestOpen")
		_action.seek(0, true)
		_action.pause()


func _onShowDone() -> void:
	super()
	playAction("chestOpen")


func _onHideDone() -> void:
	var cb := _hideDoneCallback
	super()
	if cb.is_valid():
		cb.call()


func setHideDoneCallback(callback: Callable) -> void:
	_hideDoneCallback = callback


## "{loop}-{map}" on the badge
func setData(loop: int, map: int, rewards: Array) -> void:
	(ui("_txtBadge") as Label).text = EndlessBossUtils.formatDisplayScenario(map, loop, map)
	var cells := []
	for reward in rewards:
		var cell := ItemCell.createWithData(reward)
		cell.setItemSize(Vector2(REWARD_CELL_WIDTH, REWARD_CELL_WIDTH))
		var itemId: int = reward.getID()
		cell.setItemTouchCallback(true, func(sender: Control, _type: int):
			_hintDelegate.showItemHintAtNode(itemId, 5, sender, 30))
		# after setItemSize (it colours the text white and fits the font to the cell): a fixed size here
		var txtAmount := cell.getTxtAmount()
		cell.setTxtAmountFontSize(30)
		Utility.setTextColor(txtAmount, Color("#FFFF00"))
		Utility.setOutline(txtAmount, Color.BLACK, 2)
		cells.append(cell)
	_gridViewRewards.setCells(cells, true)


func getRewardCells() -> Array: return _gridViewRewards.getCells()
