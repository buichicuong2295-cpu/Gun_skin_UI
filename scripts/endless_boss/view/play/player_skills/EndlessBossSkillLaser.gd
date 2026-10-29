## EndlessBossSkillLaser — ported from src/game/endless-boss/view/play/player-skills/laser/EndlessBossSkillLaser.js
## (+ EndlessBossSkillLaserChain.js, the chain beam mixin) The laser: a beam from the player toward the aimed monster
## every tick; damage every attack interval to every monster on it (pierce, 2000 px), or with the chain skill on:
## stops at the first monster then chains (decaying damage) up to maxChainCount; laser hit effects (pool of 6).
class_name EndlessBossSkillLaser
extends EndlessBossOverflowSkillBehavior

const NET_POOL_SIZE := 6

var _laserBullet: EndlessBossLaserBullet = null
var _damageIntervalMs := 100.0
var _lastDamageTick := 0.0
var _laserHeight := 16.0
var _netPool: Array = []
var _chainBullets: Array = []


static func createWithConfig(player, playLayer) -> EndlessBossSkillLaser:
	var config = EndlessBossConfig.EBOrbOverflowSkill.getConfig(ProtoEnum.endless_boss.OrbOverflowSkillType.LaserBullet)
	var duration: float = float(config.duration)
	var laser := EndlessBossSkillLaser.new()
	laser.initLaser(player, playLayer, {damageIntervalMs = player.getAttackSpeed() * 1000, activeMs = duration})
	laser.activate(duration)
	return laser


func getSkillType() -> int:
	return ProtoEnum.endless_boss.OrbOverflowSkillType.LaserBullet


func initLaser(player, playLayer, config: Dictionary) -> void:
	_player = player
	_playLayer = playLayer
	_damageIntervalMs = float(config.get("damageIntervalMs", 0)) if config.get("damageIntervalMs") else 100.0
	_laserHeight = float(config.get("height", 0)) if config.get("height") else 16.0
	activeClock.duration = float(config.get("activeMs", 0)) if config.get("activeMs") else 2000.0
	_initNetPool()


## attackSpeed: seconds per bullet
func setPlayerAttackSpeed(attackSpeed: float) -> void:
	_damageIntervalMs = attackSpeed * 1000


func onSkillActiveStart() -> void:
	_chainBullets = []
	_lastDamageTick = 0
	activeClock.onTickCallback = _onActiveTick


## when the first laser bullet is spawned
func _createLaserBulletIfNeeded() -> void:
	if _laserBullet:
		return
	_laserBullet = EndlessBossLaserBullet.new(_laserHeight)
	_playLayer.ui("_layoutPlayerBullets").add_child(_laserBullet)


func _chainSkill():
	return _playLayer._skillManager.getSkill(ProtoEnum.endless_boss.OrbOverflowSkillType.ChainBullet) \
		if _playLayer._skillManager else null


func _onActiveTick(dt: float) -> void:
	var target = _player.getMonsterPointedTo()
	if not is_instance_valid(target) or not _laserBullet:
		return
	var startPos: Vector2 = _player.getFirePositions()[0]
	var dir: Vector2 = (target.getPosition() - startPos).normalized()
	var bounceSkill = _chainSkill()
	var primaryTarget
	var endPos: Vector2
	if bounceSkill:
		# chain mode: the beam stops at the first monster, chains from it
		primaryTarget = _findFirstHitMonster(startPos, dir)
		if primaryTarget == null:
			primaryTarget = target
		endPos = primaryTarget.getPosition()
		_laserBullet.setColorPurple()
	else:
		# pierce: 2000 px through every monster
		primaryTarget = target
		endPos = startPos + dir * 2000
		_laserBullet.resetColor()
	_laserBullet.refreshBeam(startPos, endPos, dt)
	var bulletGroup = null
	var canChain := false
	var now: float = _playLayer.getCurTimestamp()
	if now - _lastDamageTick >= _damageIntervalMs:
		_lastDamageTick = now
		bulletGroup = getBulletGroup(ProtoEnum.endless_boss.BulletType.BulletLaserChain)
		if bulletGroup:
			# a LaserChain group taken out: always handled (the last hit when the chain skill ended meanwhile)
			if bounceSkill:
				var isMaxChain: bool = bulletGroup._chainCount >= getLaserMaxChain()
				var hasNextTarget: bool = bounceSkill.getNextTarget(primaryTarget.getPosition(), [primaryTarget.getID()],
					_playLayer._monsters) != null
				canChain = not isMaxChain or hasNextTarget
			_checkLaserDamageFirst(primaryTarget, bulletGroup, not canChain)
		else:
			_checkLaserDamageAll()
	_updateChainBeam(dt, primaryTarget, bulletGroup, canChain)
	_updateNetPositions()


func _findFirstHitMonster(startPos: Vector2, dir: Vector2):
	var monsters: Array = _playLayer._monsters
	_laserBullet.refreshBeam(startPos, startPos + dir * 2000)
	var first = null
	var minDist := INF
	for m in monsters:
		if not is_instance_valid(m) or m.isDead() or not m.isInsideScreen():
			continue
		if not _laserBullet.isHittingEntity(m):
			continue
		var d := startPos.distance_to(m.getPosition())
		if d < minDist:
			minDist = d
			first = m
	return first


func _getLaserDamage(isCritical: bool) -> float:
	var base: float = _player.getBulletDamage(_player.getBulletType())
	return roundf(base * _player.getCritDamage()) if isCritical else roundf(base)


## combine mode: one monster
func _checkLaserDamageFirst(monster, bulletGroup, isLastHit: bool) -> void:
	if not is_instance_valid(monster) or monster.isDead() or not monster.isInsideScreen():
		return
	var hitPoint: Vector2 = monster.getPosition()
	bulletGroup._chainCount += 1
	var isCritical: bool = _playLayer.getIsCritical(ProtoEnum.endless_boss.ActorType.ActorPlayer, bulletGroup.getType())
	var dmg := getLaserChainDamage(_getLaserDamage(isCritical), bulletGroup._chainCount)
	monster.beHit(dmg, isCritical)
	spawnLaserNet(hitPoint, monster, _laserBullet)
	_playLayer._checkPushActionMonsterMove(monster)
	_pushActionLaserChainHitMonster({monsterID = monster.getID(), isCritical = isCritical,
		hitPoint = {x = hitPoint.x, y = hitPoint.y, rotation = 0}}, bulletGroup.getID(), bulletGroup._chainCount, isLastHit)
	if isLastHit:
		bulletGroup.remove()
	if monster.isDead():
		returnNetsOnMonsterDead(monster)
		_playLayer._handleMonsterKilled(monster)


## pierce mode: every monster on the beam
func _checkLaserDamageAll() -> void:
	var bulletGroup = getBulletGroup(ProtoEnum.endless_boss.BulletType.BulletLaser)
	if not bulletGroup:
		return
	var monstersBeHit := []
	var deathMonsters := []
	var monsters: Array = _playLayer._monsters
	for monster in monsters:
		if not is_instance_valid(monster) or monster.isDead() or not monster.isInsideScreen():
			continue
		if not _laserBullet.isHittingEntity(monster):
			continue
		var hitPoint = _laserBullet._getHitPointWithMonster(monster)
		if hitPoint == null or not isHitPointInsideScreen(hitPoint):
			continue
		var isCritical: bool = _playLayer.getIsCritical(ProtoEnum.endless_boss.ActorType.ActorPlayer)
		monster.beHit(_getLaserDamage(isCritical), isCritical)
		spawnLaserNet(hitPoint, monster, _laserBullet)
		if monster.isDead():
			deathMonsters.append(monster)
		_playLayer._checkPushActionMonsterMove(monster)
		monstersBeHit.append({monsterID = monster.getID(), isCritical = isCritical,
			hitPoint = {x = hitPoint.x, y = hitPoint.y, rotation = 0}})
	_pushActionLaserHitMonster(monstersBeHit, bulletGroup.getID())
	bulletGroup.remove()
	for monster in deathMonsters:
		returnNetsOnMonsterDead(monster)
		_playLayer._handleMonsterKilled(monster)


func isHitPointInsideScreen(hitPoint: Vector2) -> bool:
	var win := EndlessBossUtils.visibleSize()
	return not (hitPoint.x < 0 or hitPoint.x > win.x or hitPoint.y < 0 or hitPoint.y > win.y)


## takes the first group of the type out of the play layer's groups
func getBulletGroup(bulletType: int = ProtoEnum.endless_boss.BulletType.BulletLaser):
	var groups: Array = _playLayer._bulletGroups
	for i in groups.size():
		if groups[i].getType() == bulletType:
			var g = groups[i]
			groups.remove_at(i)
			return g
	return null


func getLaserChainCombineConfig():
	var config = EndlessBossConfig.EBOrbOverflowSkill.getConfig(ProtoEnum.endless_boss.OrbOverflowSkillType.LaserChainCombine)
	return config.detail if config else null


func getLaserMaxChain() -> int:
	var c = getLaserChainCombineConfig()
	return int(c.get("maxChainCount", 0)) if c else 1


func getLaserMaxChainDecay() -> int:
	var c = getLaserChainCombineConfig()
	return int(c.get("maxChainDecay", 0)) if c else 1


func getLaserChainDecay() -> float:
	var c = getLaserChainCombineConfig()
	return float(c.get("chainDamageDecay", 0)) if c else 1.0


func getLaserChainDamage(baseDamage: float, chainCount: int) -> float:
	var numDecay := mini(chainCount - 1, getLaserMaxChainDecay() - 1)
	return roundf(roundf(baseDamage) * pow(getLaserChainDecay(), numDecay))


func _pushActionLaserHitMonster(monsters: Array, bulletGroupID: int) -> void:
	_playLayer.pushAction({skillLaserHitMonster = {monsters = monsters, bulletGroupID = bulletGroupID}})


func _pushActionLaserChainHitMonster(monster: Dictionary, bulletGroupID: int, indexChain: int, isChainEnd: bool) -> void:
	_playLayer.pushAction({skillLaserChainHitMonster = {bulletGroupID = bulletGroupID, monster = monster,
		indexChain = indexChain, isChainEnd = isChainEnd}})


# ──────────────────────── chain beams (EndlessBossSkillLaserChainMixin) ────────────────────────

## primary -> next -> ... (getLaserMaxChain beams); damage only in a damage tick (bulletGroup)
func _updateChainBeam(dt: float, primaryTarget, bulletGroup, _canChain: bool) -> void:
	var chainSkill = _chainSkill()
	if not chainSkill:
		_clearChainBullets()
		if bulletGroup:
			bulletGroup.remove()
		return
	var maxChains := getLaserMaxChain()
	var visited := [primaryTarget.getID()]
	var fromTarget = primaryTarget
	var activeCount := 0
	for i in maxChains - 1:
		var nextTarget = chainSkill.getNextTarget(fromTarget.getPosition(), visited, _playLayer._monsters)
		if not is_instance_valid(nextTarget):
			break
		if i >= _chainBullets.size() or not _chainBullets[i]:
			var b := EndlessBossLaserBullet.new(_laserHeight)
			b.setColorPurple()
			_playLayer.ui("_layoutPlayerBullets").add_child(b)
			if i >= _chainBullets.size():
				_chainBullets.resize(i + 1)
			_chainBullets[i] = b
		_chainBullets[i].refreshBeam(fromTarget.getPosition(), nextTarget.getPosition(), dt)
		if bulletGroup:
			var tempVisited := visited + [nextTarget.getID()]
			var isLastChain: bool = i + 2 >= maxChains or chainSkill.getNextTarget(nextTarget.getPosition(), tempVisited,
				_playLayer._monsters) == null
			_checkChainLaserDamage(_chainBullets[i], nextTarget, i + 2, bulletGroup, isLastChain)
		visited.append(nextTarget.getID())
		fromTarget = nextTarget
		activeCount += 1
	for j in range(activeCount, _chainBullets.size()):
		if _chainBullets[j]:
			_chainBullets[j].clearBeam()
	if bulletGroup:
		bulletGroup.remove()


func _checkChainLaserDamage(bullet, target, chainCount: int, bulletGroup, isLastChain: bool) -> void:
	if not is_instance_valid(target) or target.isDead():
		return
	var isCritical: bool = _playLayer.getIsCritical(ProtoEnum.endless_boss.ActorType.ActorPlayer, bulletGroup.getType())
	var dmg := getLaserChainDamage(_getLaserDamage(isCritical), chainCount)
	target.beHit(dmg, isCritical)
	var hitPoint = bullet._getHitPointWithMonster(target)
	if hitPoint == null:
		hitPoint = target.getPosition()
	spawnLaserNet(hitPoint, target, bullet)
	_playLayer._checkPushActionMonsterMove(target)
	_pushActionLaserChainHitMonster({monsterID = target.getID(), isCritical = isCritical,
		hitPoint = {x = hitPoint.x, y = hitPoint.y, rotation = 0}}, bulletGroup.getID(), chainCount, isLastChain)
	if target.isDead():
		returnNetsOnMonsterDead(target)
		_playLayer._handleMonsterKilled(target)


func _clearChainBullets() -> void:
	for b in _chainBullets:
		if is_instance_valid(b):
			b.remove()
	_chainBullets = []


# ──────────────────────── cleanup / hit effects ────────────────────────

func destroy() -> void:
	_destroyLaser()


func _destroyLaser() -> void:
	if _laserBullet:
		_laserBullet.remove()
		_laserBullet = null
	_clearChainBullets()
	_destroyNetPool()


func syncBuff() -> void:
	if _player:
		_damageIntervalMs = _player.getAttackSpeed() * 1000


func _initNetPool() -> void:
	_netPool = []
	var layout := _getNetLayout()
	for i in NET_POOL_SIZE:
		var net := EndlessBossSpine.make(Res.spine_endless_boss_fx_laser)
		net.setSkin("red")
		net.visible = false
		net.setTimeScale(0)
		net.set_meta(&"inUse", false)
		layout.add_child(net)
		_netPool.append(net)


## _layoutPlayerBullets.addChild(net, 10): over the player's bullets (added later too), under the player. A
## z_index would add up with the play layer's and draw them over the HUD: a full-screen layout right after
## _layoutPlayerBullets instead (same origin, so the same play-space positions)
func _getNetLayout() -> Control:
	var bullets: Control = _playLayer.ui("_layoutPlayerBullets")
	var layout := bullets.get_parent().get_node_or_null("_layoutLaserNets") as Control
	if layout == null:
		layout = Control.new()
		layout.name = "_layoutLaserNets"
		layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bullets.add_sibling(layout)
		layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return layout


static func _angleDeg(bullet) -> float:
	var d: Vector2 = bullet._endPos - bullet._startPos
	return rad_to_deg(atan2(d.y, d.x))


## the hit effect on the monster, turned along the beam; back to the pool when done or the monster died
func spawnLaserNet(_hitPos, monster, bullet) -> void:
	if not is_instance_valid(monster):
		return
	var net = _getNetFromPool()
	if not net:
		return
	net.set_meta(&"inUse", true)
	net.set_meta(&"target", monster)
	net.set_meta(&"bullet", bullet)
	net.position = EndlessBossEntity.toView(monster.getPosition())
	net.visible = true
	net.setTimeScale(1)
	net.setAnimation(0, "head", false)
	if bullet and bullet._startPos != null and bullet._endPos != null:
		net.rotation_degrees = -_angleDeg(bullet)
	net.setCompleteListener(func(_a): _returnNetToPool(net))


func _returnNetToPool(net) -> void:
	if not is_instance_valid(net):
		return
	net.set_meta(&"inUse", false)
	net.set_meta(&"target", null)
	net.set_meta(&"bullet", null)
	net.visible = false
	net.setCompleteListener(Callable())
	net.setTimeScale(0)


func returnNetsOnMonsterDead(monster) -> void:
	for net in _netPool:
		if net.get_meta(&"inUse", false) and (net.get_meta(&"target") if net.has_meta(&"target") else null) == monster:
			_returnNetToPool(net)


func _updateNetPositions() -> void:
	for net in _netPool:
		if not net.get_meta(&"inUse", false):
			continue
		var target = (net.get_meta(&"target") if net.has_meta(&"target") else null)
		if not is_instance_valid(target):
			_returnNetToPool(net)
			continue
		net.position = EndlessBossEntity.toView(target.getPosition())
		var bullet = (net.get_meta(&"bullet") if net.has_meta(&"bullet") else null)
		if is_instance_valid(bullet) and bullet._startPos != null and bullet._endPos != null:
			net.rotation_degrees = -_angleDeg(bullet) - 90


func _getNetFromPool():
	for net in _netPool:
		if not net.get_meta(&"inUse", false):
			return net
	return null


func _destroyNetPool() -> void:
	for net in _netPool:
		if is_instance_valid(net):
			net.queue_free()
	_netPool = []
