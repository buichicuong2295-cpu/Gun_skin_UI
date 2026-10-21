## PinballConstants — ported from src/game/wheel/view/pinball/PinballConstants.js + PinballOrbitConfig.js
## The pinball: 4 shot forces, the best hole (1), highlighted holes, which _rewardN layout shows each gift index;
## the ball paths precomputed per force and hole (res pinball_orbit.bin: u8 nForce, u8 nReward, then per force /
## reward: u8 nPath, per path u16 nPoint + nPoint x 2 float32 (Cocos points in _layoutPhysic), u16 nCollision +
## u16 indices; little endian).
class_name PinballConstants
extends RefCounted

const VELOCITY_COUNT := 4
const SPECIAL_HOLE_IDS := [1]
const HIGHLIGHTED_HOLE_IDS := [1, 2, 3]
const SHOOT_COOLDOWN_TIME := 0.0
const AUTO_SHOOT_COOLDOWN_TIME := 0.1
const REWARD_PREFIX := "_reward"
## gift index -> _rewardN (left to right, top to bottom)
const MAP_LAYOUT_HOLE_ID := {7: 1, 4: 2, 5: 3, 8: 4, 1: 5, 11: 6, 3: 7, 12: 8, 6: 9, 9: 10, 10: 11, 2: 12}
const CACHE_KEY_TUTORIAL := "CACHE_KEY_TUTORIAL"

## force -> reward layout id -> [Orbit]
static var _pathsByReward := {}
static var _initialized := false


static func isInitialized() -> bool:
	return _initialized


static func initFromFile(path: String = Res.pinball_orbit_bin) -> void:
	if _initialized:
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_warning("PinballConstants: no orbit file " + path)
		return
	initWithData(f.get_buffer(f.get_length()))


static func initWithData(data: PackedByteArray) -> void:
	if data.is_empty():
		return
	var sp := StreamPeerBuffer.new()
	sp.data_array = data
	sp.big_endian = false
	var obj := {}
	var nForce := sp.get_u8()
	var nReward := sp.get_u8()
	for force in nForce:
		obj[force] = {}
		for reward in range(1, nReward + 1):
			var paths := []
			var nPath := sp.get_u8()
			for p in nPath:
				var orbit := Orbit.new()
				var nPoint := sp.get_u16()
				var pts := PackedVector2Array()
				pts.resize(nPoint)
				for i in nPoint:
					var x := sp.get_float()
					var y := sp.get_float()
					pts[i] = Vector2(x, y)
				orbit.points = pts
				var nCol := sp.get_u16()
				var cols := PackedInt32Array()
				cols.resize(nCol)
				for i in nCol:
					cols[i] = sp.get_u16()
				orbit.collisionIndices = cols
				paths.append(orbit)
			obj[force][reward] = paths
	_pathsByReward = obj
	_initialized = true


## a random path of that force to the hole (gift index)
static func getPathToReward(forceId: int, holeId: int) -> Orbit:
	var paths := getPathsToReward(forceId, holeId)
	return paths.pick_random() if paths.size() > 0 else null


static func getPathsToReward(forceId: int, holeId: int) -> Array:
	var byForce: Dictionary = _pathsByReward.get(forceId, {})
	return byForce.get(MAP_LAYOUT_HOLE_ID.get(holeId, -1), [])


## the converter misses the "pinball-milestone/*" frames: [node name, frame, cap insets (Rect2, zero = none)]
const MILESTONE_LAYOUT_FRAMES := [
	["_imgBg", "pinball-milestone/frame_milestone.png", Rect2()],
	["_imgProgressBg", "pinball-milestone/milestone_01.png", Rect2(16, 10, 28, 9)],
	["_imgProgress", "pinball-milestone/milestone_02.png", Rect2(10, 6, 10, 7)],
	["_imgBigRewardBg", "pinball-milestone/grand-reward.png", Rect2()],
	["_imgHintBg", "pinball-milestone/frame_note.png", Rect2(21, 10, 13, 11)]]
const MS_POPUP_FRAMES := [
	["_imgBgr", "pinball-milestone/popup.png", Rect2()],
	["_imgProgressBgr", "pinball-milestone/milestone_01_vertical.png", Rect2(11, 48, 12, 455)],
	["_imgProgress", "pinball-milestone/milestone_02_vertical.png", Rect2(11, 11, 1, 14)],
	["_imgLine", "pinball-milestone/line.png", Rect2()],
	["_imgHintBg", "pinball-milestone/hint-frame.png", Rect2()]]
const MS_FINAL_FRAMES := [
	["_imgProgressBgr", "pinball-milestone/milestone_01_vertical.png", Rect2(11, 38, 12, 465)],
	["_imgProgress", "pinball-milestone/milestone_02_vertical.png", Rect2(11, 11, 1, 14)],
	["_imgProgressMax", "pinball-milestone/milestone_02_vertical.png", Rect2(11, 11, 1, 14)],
	["_imgTokenBg", "pinball-milestone/frame_token.png", Rect2()]]
const MS_WIDGET_FRAMES := [
	["_imgMilestone", "pinball-milestone/frame_gift.png", Rect2()],
	["_imgMilestoneBlack", "pinball-milestone/frame_gift.png", Rect2()],
	["_imgTokenBg", "pinball-milestone/frame_token.png", Rect2()]]


## sets the frames on the nodes found by lookup(name) -> Control
static func applyFrames(lookup: Callable, frames: Array) -> void:
	for f in frames:
		var node = lookup.call(f[0])
		if node is Control:
			StreakDailyRewardPopup.setFrame(node, f[1], f[2])


## PinballOrbitInfo
class Orbit extends RefCounted:
	var points := PackedVector2Array()
	var collisionIndices := PackedInt32Array()
