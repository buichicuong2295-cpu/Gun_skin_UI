## Event36ToolStateData — ported from src/game/event/event36/data/Event36DiveData.js (Event36ToolStateData)
## Mine detector / buoy stock and limits, the detector reveal of the next tier, the buoy armed flag.
class_name Event36ToolStateData
extends RefCounted

var _mineDetectorRemaining: int = 0
var _buoyRemaining: int = 0
var _mineDetectorLimitPerTurn: int = 0
var _buoyLimitPerTurn: int = 0
var _mineDetectorFreeRemaining: int = 0
var _revealedNextTier: int = 0  # Event36CurrentTier.RevealedNextTier: 0 none, 1 safe, 2 trap
var _buoyArmed := false


func setMineDetectorRemaining(v) -> void: _mineDetectorRemaining = int(Event36Constants.toNumber(v))
func getMineDetectorRemaining() -> int: return _mineDetectorRemaining
func setBuoyRemaining(v) -> void: _buoyRemaining = int(Event36Constants.toNumber(v))
func getBuoyRemaining() -> int: return _buoyRemaining
func setMineDetectorLimitPerTurn(v) -> void: _mineDetectorLimitPerTurn = int(Event36Constants.toNumber(v))
func getMineDetectorLimitPerTurn() -> int: return _mineDetectorLimitPerTurn
func setBuoyLimitPerTurn(v) -> void: _buoyLimitPerTurn = int(Event36Constants.toNumber(v))
func getBuoyLimitPerTurn() -> int: return _buoyLimitPerTurn
func setMineDetectorFreeRemaining(v) -> void: _mineDetectorFreeRemaining = int(Event36Constants.toNumber(v))
func getMineDetectorFreeRemaining() -> int: return _mineDetectorFreeRemaining
func setRevealedNextTier(v) -> void: _revealedNextTier = int(Event36Constants.toNumber(v))
func getRevealedNextTier() -> int: return _revealedNextTier
func setBuoyArmed(v) -> void: _buoyArmed = bool(v)
func isBuoyArmed() -> bool: return _buoyArmed


## ica.proto.event36.ToolStateInfo; null when the message is absent
static func createFromProtobuf(pb) -> Event36ToolStateData:
	if not pb is Dictionary:
		return null
	var data := Event36ToolStateData.new()
	data.setMineDetectorRemaining(pb.get("mineDetectorRemaining", 0))
	data.setBuoyRemaining(pb.get("buoyRemaining", 0))
	data.setMineDetectorLimitPerTurn(pb.get("mineDetectorLimitPerTurn", 0))
	data.setBuoyLimitPerTurn(pb.get("buoyLimitPerTurn", 0))
	data.setMineDetectorFreeRemaining(pb.get("mineDetectorFreeRemaining", 0))
	data.setRevealedNextTier(pb.get("revealedNextTier", 0))
	data.setBuoyArmed(pb.get("buoyArmed", false))
	return data
