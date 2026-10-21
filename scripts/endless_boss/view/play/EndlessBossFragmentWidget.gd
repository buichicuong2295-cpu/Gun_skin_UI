## EndlessBossFragmentWidget — ported from src/game/endless-boss/view/play/EndlessBossFragmentWidget.js
## The fragments of a boss phase, on the boss HP bar at the previous phase's HP threshold; claimed when the phase is
## reached (the play layer flies the token to the milestone bar and hides it).
class_name EndlessBossFragmentWidget
extends BaseNode

var _phaseHPPercent := 0.0
var _fragments := 0
var _isClaimed := false
var _layoutHud: Control = null


static func create() -> EndlessBossFragmentWidget:
	var w := EndlessBossFragmentWidget.new()
	w.syncAllChild(Ccs.EndlessBossFragmentWidget)
	w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w.visible = false
	return w


func setLayoutHud(layoutHud: Control) -> void: _layoutHud = layoutHud


func initFragments(phaseHPPercent: float, fragments: int) -> void:
	_phaseHPPercent = phaseHPPercent
	_fragments = fragments
	_isClaimed = false
	(ui("_txtAmount") as Label).text = "x" + str(fragments)
	visible = true


## percent: 0..100 along the bar, 2 px over its bottom (Cocos y = 2)
func showAtHPBar(hpBarBgr: Control, percent: float) -> void:
	if not hpBarBgr or _isClaimed:
		return
	position = Vector2(percent / 100 * hpBarBgr.size.x, hpBarBgr.size.y - 2)
	visible = true


func isClaimed() -> bool: return _isClaimed
func setClaimed(claimed: bool) -> void: _isClaimed = claimed
func getPhaseHPPercent() -> float: return _phaseHPPercent
func getFragments() -> int: return _fragments
