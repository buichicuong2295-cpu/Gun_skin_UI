## EndlessBossSkillChain — ported from src/game/endless-boss/view/play/player-skills/bounce/EndlessBossSkillBounce.js
## The chain bullets: after a hit the bullet jumps to the nearest monster in range (not hit yet), up to maxChains
## times, damage x chainDamageDecay per jump.
class_name EndlessBossSkillChain
extends EndlessBossOverflowSkillBehavior

var _maxChains := 3
var _chainRange := 400.0
var _chainDamageRatio := 0.5


static func createWithConfig(player, playLayer) -> EndlessBossSkillChain:
	var config = EndlessBossConfig.EBOrbOverflowSkill.getConfig(ProtoEnum.endless_boss.OrbOverflowSkillType.ChainBullet)
	var duration: float = float(config.duration)
	var s := EndlessBossSkillChain.new()
	var d = config.detail if config.detail else {}
	s.initChain(player, playLayer, {maxChains = d.get("maxChainCount", 0), chainSearchRadius = d.get("chainSearchRadius", 0),
		chainDamageDecay = d.get("chainDamageDecay", 0)})
	s.activate(duration)
	return s


func getSkillType() -> int:
	return ProtoEnum.endless_boss.OrbOverflowSkillType.ChainBullet


func initChain(player, playLayer, config: Dictionary) -> void:
	_player = player
	_playLayer = playLayer
	_maxChains = int(config.get("maxChains", 0)) if config.get("maxChains") else 3
	_chainRange = float(config.get("chainSearchRadius", 0)) if config.get("chainSearchRadius") else 400.0
	_chainDamageRatio = float(config.get("chainDamageDecay", 0)) if config.get("chainDamageDecay") else 0.5


func getChainDamage(baseDamage: float, chainCount: int = 0) -> float:
	if chainCount <= 0:
		return baseDamage
	return roundf(baseDamage * pow(_chainDamageRatio, chainCount))


func deactivate() -> void:
	activeClock.isRunning = false


## the nearest live monster on screen within the range from fromPos, not in visited (ids)
func getNextTarget(fromPos: Vector2, visited: Array, monsters: Array):
	var best = null
	var bestDist := _chainRange
	for m in monsters:
		if not is_instance_valid(m) or m.isDead() or m.getID() in visited:
			continue
		if not m.isInsideScreen():
			continue
		var d := fromPos.distance_to(m.getPosition())
		if d < bestDist:
			best = m
			bestDist = d
	return best


func destroy() -> void:
	deactivate()


func pushActionChainBulletHitMonster(bulletGroup, monster, isCritical: bool, isChainEnd: bool) -> void:
	_playLayer._checkPushActionBulletMove(bulletGroup)
	_playLayer._checkPushActionMonsterMove(monster)
	_playLayer.pushAction({skillChainBulletHitMonster = {bulletGroupID = bulletGroup.getID(), monsterID = monster.getID(),
		isCritical = isCritical, isChainEnd = isChainEnd}})
