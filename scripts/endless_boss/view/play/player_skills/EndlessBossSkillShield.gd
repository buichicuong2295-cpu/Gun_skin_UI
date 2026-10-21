## EndlessBossSkillShield — ported from src/game/endless-boss/view/play/player-skills/shield/EndlessBossSkillShield.js
## An extra shield (shieldHpRatio x player max HP, more per stack) that takes the damage before the HP; broken =
## the skill ends (the HUD countdown is cleared).
class_name EndlessBossSkillShield
extends EndlessBossOverflowSkillBehavior

var _shieldHp := 0.0
var _maxShieldHp := 0.0
var _baseShieldHp := 0.0
var _isShieldActive := false


static func createWithConfig(player, playLayer) -> EndlessBossSkillShield:
	var config = EndlessBossConfig.EBOrbOverflowSkill.getConfig(ProtoEnum.endless_boss.OrbOverflowSkillType.ExtraShield)
	var duration: float = float(config.duration)
	var s := EndlessBossSkillShield.new()
	var d = config.detail if config.detail else {}
	s.initShield(player, playLayer, {shieldHpRatio = d.get("shieldHpRatio", 0), cooldownMs = duration})
	s.activate(duration)
	return s


func getSkillType() -> int:
	return ProtoEnum.endless_boss.OrbOverflowSkillType.ExtraShield


func initShield(player, playLayer, config: Dictionary) -> void:
	_player = player
	_playLayer = playLayer
	var ratio: float = float(config.get("shieldHpRatio", 0)) if config.get("shieldHpRatio") else 0.3
	_baseShieldHp = roundf(float(player._maxHP) * ratio)
	_maxShieldHp = _baseShieldHp
	_shieldHp = _baseShieldHp
	# no timer end: only broken
	activeClock.duration = 9007199254740991.0
	cooldownClock.duration = float(config.get("cooldownMs", 0)) if config.get("cooldownMs") else 8000.0


func onSkillActiveStart() -> void:
	_isShieldActive = true


func onSkillCooldownDone() -> void:
	activeClock.start(getCurTimestamp())


func destroy() -> void:
	_isShieldActive = false
	_shieldHp = 0
	_maxShieldHp = 0


func stackDuration(additionalMs: float) -> void:
	super(additionalMs)
	_maxShieldHp += _baseShieldHp
	_shieldHp += _baseShieldHp


func isShieldActive() -> bool: return _isShieldActive


## the damage left once the shield took its part
func absorbDamage(damage: float) -> float:
	if not _isShieldActive or damage <= 0:
		return damage
	var absorbed := minf(damage, _shieldHp)
	_shieldHp -= absorbed
	if _shieldHp <= 0:
		_onShieldBreak()
	return damage - absorbed


func getShieldHp() -> float: return _shieldHp
func getMaxShieldHp() -> float: return _maxShieldHp


func _onShieldBreak() -> void:
	_isShieldActive = false
	onSkillActiveDone()
	if _playLayer:
		_playLayer.onOverflowSkillBreak(getSkillType())


func onSkillActiveDone() -> void:
	super()
	if _player:
		_player.enableAnimShieldAura(false)
