## EndlessBossPlayer — ported from src/game/endless-boss/view/play/EndlessBossPlayer.js
## The player: skin (gun skin + wings) aimed at the nearest monster, aura / shield spines, HP bar (blinks under
## 25%), shield bar; moves toward the touch (speed per expected frame, kept inside the margins and under the boss),
## invincible for a while after a hit, damage reduction then the shield then the HP, heal orb, laser point.
class_name EndlessBossPlayer
extends EndlessBossActor

var _manager: EndlessBossManager = null
var _inventory: EndlessBossInventoryData = null
var _playLayer = null
var _direction := Vector2.ZERO
var _speed := 0.0
## 0 like the JS: no hit during the first invincible time either
var _lastTimeBeHit := 0.0
## ms
var _invincibleTime := 0.0
var _monsterPointedTo = null
var _hpChanges: Array = []
var _shieldBarMaxWidth := 0.0
var _shieldBarHeight := 0.0
var _nodePlayerSkin: EndlessBossPlayerSkin = null
var _spineAura: EndlessBossSpine = null
var _spineShield: EndlessBossSpine = null
var _spineLaserPoint: EndlessBossSpine = null
var _hpBlink: Tween = null
var _hpTween: Tween = null


static func create() -> EndlessBossPlayer:
	var p := EndlessBossPlayer.new()
	p.syncAllChild(Ccs.EndlessBossPlayer)
	EndlessBossUi.preferOwnNodes(p)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p._manager = EndlessBossManager.getInstance()
	p._inventory = p._manager.getData().getInventory()
	p._setType(ProtoEnum.endless_boss.ActorType.ActorPlayer)
	p._initUI()
	p._adjust()
	return p


func _adjust() -> void:
	var holder: Control = ui("_spineLaserPoint")
	_spineLaserPoint = EndlessBossSpine.make(Res.spine_endless_boss_fx_laser)
	holder.add_child(_spineLaserPoint)
	_spineLaserPoint.position = holder.pivot_offset
	_spineLaserPoint.setSkin("red")
	holder.visible = false
	_spineLaserPoint.setTimeScale(0)


func _initUI() -> void:
	_nodePlayerSkin = EndlessBossPlayerSkin.adoptFrom(ui("_nodePlayerSkin"))
	_nodePlayerSkin.setIsIngame(true)
	_addAura()
	setScale(EndlessBossUtils.getPlayElementsScale())


func _addAura() -> void:
	var nodeAura: Control = ui("_nodeAura")
	_spineAura = EndlessBossSpine.make(Res.spine_endless_boss_ingame_player_aura)
	nodeAura.add_child(_spineAura)
	_spineAura.position = nodeAura.size * 0.5
	_animAuraIdle()
	_spineAura.scale = Vector2.ONE * 1.2
	_spineAura.setCompleteListener(func(anim):
		if anim == "fx_heal" or anim == "fx_orb":
			_animAuraIdle())
	_spineShield = EndlessBossSpine.make(Res.spine_endless_boss_ingame_player_aura)
	_spineShield.setTimeScale(0)
	_spineShield.visible = false
	_spineShield.setAnimation(0, "fx_orb", true)
	nodeAura.add_child(_spineShield)
	_spineShield.position = nodeAura.size * 0.5
	var bar: Control = ui("_imgShieldBar")
	_shieldBarMaxWidth = bar.size.x
	_shieldBarHeight = bar.size.y


func animFire() -> void:
	_nodePlayerSkin.animFire()


func setPlayLayer(playLayer) -> void: _playLayer = playLayer
func setBuffData(buffData: EndlessBossBuffData) -> void: _buffData = buffData


## endless_boss.PlayerConfig
func setServerPlayerConfig(playerConfig) -> void:
	setServerConfig(playerConfig, _buffData)
	_invincibleTime = float(playerConfig.get("invincibleTime", 0)) * 1000
	_speed = float(playerConfig.get("speed", 0))
	_updatePlayerHP()
	_nodePlayerSkin.setSkins(playerConfig.get("skinIDs", []))
	EventUiUtils.setY(ui("_spineLaserPoint"), _nodePlayerSkin.getGunSkinHeight())


func _clampScreenPos(screenPos: Vector2) -> Vector2:
	var win := EndlessBossUtils.visibleSize()
	var s := EndlessBossUtils.getPlayElementsScale()
	var leftOffset := 100 * s
	var rightOffset := 100 * s
	var bottomOffset := 150 * s
	var topOffset := 150 * s
	var boss = _playLayer.getBoss()
	if boss and boss.isLimitTopOffset():
		var bossOffset: float = win.y - boss.getPosition().y
		bossOffset += 200 * s
		topOffset = maxf(topOffset, bossOffset)
	screenPos.x = clampf(screenPos.x, leftOffset, win.x - rightOffset)
	screenPos.y = clampf(screenPos.y, bottomOffset, win.y - topOffset)
	return screenPos


## touch move v2: toward pos (Cocos) at the speed of one expected frame
func updatePosition(dt: float, pos) -> void:
	_direction = Vector2.ZERO
	if pos == null:
		return
	var curPos: Vector2 = getPosition()
	var timeScale := dt / EndlessBossUtils.EXPECTED_DT
	var delta: Vector2 = pos - curPos
	var direction := delta.normalized() if delta.length() > 0 else Vector2.ZERO
	var dist := delta.length()
	var speed := _speed
	speed += speed * _buffData.getBuffValue(ProtoEnum.endless_boss.BuffType.BuffMovementSpeed)
	var step := speed * timeScale
	_direction = direction
	var nextPos: Vector2
	if step >= dist:
		nextPos = pos
	else:
		nextPos = curPos + direction * step
	var screenPos := _clampScreenPos(nextPos)
	var nodeDirection: Control = ui("_nodeDirection")
	nodeDirection.rotation_degrees = EndlessBossUtils.getRotationByDirection(_direction)
	nodeDirection.visible = _direction.x != 0 or _direction.y != 0
	setPosition(screenPos)
	_updateDebugCircles()


## touch move v1 (joystick)
func updateDirection(dt: float, direction) -> void:
	_direction = Vector2.ZERO
	if direction == null:
		return
	_direction = direction
	var curPos: Vector2 = getPosition()
	var timeScale := dt / EndlessBossUtils.EXPECTED_DT
	var speed := _speed
	speed += speed * _buffData.getBuffValue(ProtoEnum.endless_boss.BuffType.BuffMovementSpeed)
	var step := speed * timeScale
	var screenPos := _clampScreenPos(curPos + _direction * step)
	var nodeDirection: Control = ui("_nodeDirection")
	nodeDirection.rotation_degrees = EndlessBossUtils.getRotationByDirection(_direction)
	nodeDirection.visible = _direction.x != 0 or _direction.y != 0
	setPosition(screenPos)
	_updateDebugCircles()


func getDirection() -> Vector2: return _direction


func getScreenRotation() -> float:
	return _nodePlayerSkin.rotation_degrees


func canBeHit() -> bool:
	var now: float = _playLayer.getTimeElapsedMs()
	return now - _lastTimeBeHit >= _invincibleTime


func beHit(damage: float, isCritical: bool) -> void:
	if not canBeHit():
		return
	_lastTimeBeHit = _playLayer.getTimeElapsedMs()
	_beHitProcess(damage, isCritical)


func beHitBySkill(damage: float, isCritical: bool) -> void:
	_beHitProcess(damage, isCritical)


func _shieldSkill():
	if _playLayer and _playLayer._skillManager:
		return _playLayer._skillManager.getSkill(ProtoEnum.endless_boss.OrbOverflowSkillType.ExtraShield)
	return null


## damage reduction, then the shield, then the HP (the red flash only when the HP is hit)
func _beHitProcess(damage: float, isCritical: bool) -> void:
	var reduction := minf(_buffData.getBuffValue(ProtoEnum.endless_boss.BuffType.BuffDamageReduction), 1)
	damage = maxf(0, roundf(damage * (1 - reduction)))
	var shieldSkill = _shieldSkill()
	if shieldSkill:
		damage = shieldSkill.absorbDamage(damage)
		_updateShieldHp()
		_animShieldHit()
		if damage <= 0:
			return
	_showShadowRed()
	_hp = maxf(0, _hp - damage)
	_updatePlayerHP()
	_showTxtDamage(damage, isCritical)


func _updateShieldHp() -> void:
	var shieldSkill = _shieldSkill()
	if not shieldSkill:
		return
	var shieldHp: float = shieldSkill.getShieldHp()
	var maxShieldHp: float = shieldSkill.getMaxShieldHp()
	(ui("_txtShield") as Label).text = MeowUtils.formatNumber(shieldHp, 13)
	var ratio := clampf(shieldHp / maxShieldHp, 0, 1) if maxShieldHp > 0 else 0.0
	(ui("_imgShieldBar") as Control).size = Vector2(_shieldBarMaxWidth * ratio, _shieldBarHeight)


func _animShieldHit() -> void:
	EndlessBossUi._killTween(_spineShield, &"_ebShieldHit")
	var t := _spineShield.create_tween()
	_spineShield.set_meta(&"_ebShieldHit", t)
	t.tween_property(_spineShield, "modulate", Color(1, 80 / 255.0, 80 / 255.0, _spineShield.modulate.a), 0.05)
	t.tween_property(_spineShield, "modulate", Color(1, 1, 1, _spineShield.modulate.a), 0.15)


func _showShadowRed() -> void:
	_nodePlayerSkin.showShadowRed((_invincibleTime / 1000) / 2)


func _updatePlayerHP() -> void:
	if _updateProgressHP() <= 0:
		_playLayer.showWaitingResult()


## the bar to hp / maxHP in 0.15 s, the text blinks red under 25%
func _updateProgressHP() -> float:
	var percent := clampf(_hp / _maxHP, 0, 1) if _maxHP > 0 else 0.0
	var bar: Range = ui("_progressBarHP")
	if _hpTween:
		_hpTween.kill()
	_hpTween = bar.create_tween()
	_hpTween.tween_property(bar, "value", percent * bar.max_value, 0.15)
	var txt: Label = ui("_txtHP")
	if percent <= 0.25:
		if not _hpBlink:
			_hpBlink = txt.create_tween().set_loops()
			_hpBlink.tween_property(txt, "modulate", Color.RED, 0.25)
			_hpBlink.tween_property(txt, "modulate", Color.WHITE, 0.25)
	else:
		if _hpBlink:
			_hpBlink.kill()
			_hpBlink = null
		txt.modulate = Color.WHITE
	txt.text = MeowUtils.formatNumber(_hp, 13)
	return percent


func onEatOrbDone(orb) -> void:
	if orb.getType() == ProtoEnum.endless_boss.OrbType.OrbV2Defense:
		if not isFullHP():
			_animAuraEatOrbHeal()
			var hpChanged: float = _hpChanges.pop_back() if not _hpChanges.is_empty() else 0.0
			if hpChanged > 0:
				_showTxtHeal(hpChanged)
	Sound.playSoundEffect(SoundEffects.endless_boss_orb_eat)


func activeSkill(type: int) -> void:
	match type:
		ProtoEnum.endless_boss.OrbOverflowSkillType.ExtraShield:
			enableAnimShieldAura(true)
		ProtoEnum.endless_boss.OrbOverflowSkillType.LaserBullet:
			(ui("_spineLaserPoint") as Control).visible = true
			_spineLaserPoint.setTimeScale(1)


func deActiveSkill(type: int) -> void:
	if type == ProtoEnum.endless_boss.OrbOverflowSkillType.LaserBullet:
		(ui("_spineLaserPoint") as Control).visible = false
		_spineLaserPoint.setTimeScale(0)


func _animAuraIdle() -> void:
	_spineAura.setAnimation(0, "aura", true)


func _animAuraEatOrbHeal() -> void:
	_spineAura.setAnimation(0, "fx_heal", false)


func _animAuraEatOrbNormal() -> void:
	_spineAura.setAnimation(0, "fx_orb", false)


func enableAnimShieldAura(b: bool) -> void:
	(ui("_imgShieldBgr") as Control).visible = b
	_spineShield.visible = b
	_spineShield.setTimeScale(1.0 if b else 0.0)
	if b:
		_updateShieldHp()


func pointTo(monster) -> void:
	_monsterPointedTo = monster
	if not monster:
		return
	_nodePlayerSkin.rotation_degrees = EndlessBossUtils.getRotationFromTo(getPosition(), monster.getPosition())


func getMonsterPointedTo(): return _monsterPointedTo


func getAttackSpeed() -> float:
	return _attackSpeed - _attackSpeed * _buffData.getBuffValue(ProtoEnum.endless_boss.BuffType.BuffAttackSpeed)


func getNumBullets() -> int:
	return 1 + _buffData.getBuffValueInt(ProtoEnum.endless_boss.BuffType.BuffMoreBullet)


func _getFirePoints() -> Array:
	return EndlessBossConfig.EBPlayer.FIRE_POINTS


func checkFire(curTimestamp: float) -> bool:
	var isFire := super(curTimestamp)
	if isFire:
		animFire()
	return isFire


## endless_boss.CurrentPlayerInfo, SceneInfo (continue game)
func updateCurrentPlayerInfo(playerInfo, sceneInfo) -> void:
	setPosition(EndlessBossUtils.getScreenPosFromProtoPosition(playerInfo.get("position", {}), sceneInfo))
	_hp = float(playerInfo.get("hp", 0))
	_updatePlayerHP()
	setLastFire(float(playerInfo.get("lastFireTimestamp", 0)))


func getCritDamage() -> float:
	return _critDamage + _buffData.getBuffValue(ProtoEnum.endless_boss.BuffType.BuffCritDamage)


## EndlessBossBuffData.OrbBuff: the heal is applied at once
func applyBuffImmediately(orbBuff) -> void:
	for buffType in orbBuff.getBuffTypes():
		var buffValue: float = orbBuff.getBuffValue(buffType)
		if buffType == ProtoEnum.endless_boss.BuffType.BuffHeal:
			var hpAdd := roundf(_maxHP * buffValue)
			var newHP := minf(_hp + hpAdd, _maxHP)
			_hpChanges.append(newHP - _hp)
			_hp = newHP
			_updatePlayerHP()
