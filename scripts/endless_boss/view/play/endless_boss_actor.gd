## EndlessBossActor — ported from src/game/endless-boss/view/play/EndlessBossActorBehavior.js
## (+ EndlessBossSkillActorBehavior: the skill phase callbacks, no-op here) An actor of the play (player, monster):
## type, hp, attack (+ buffs), attack speed, bullets, crit damage, fire points / direction, fire timing, the
## floating damage / heal texts.
class_name EndlessBossActor
extends EndlessBossEntity

var _type := 0
var _hp := 0.0
var _maxHP := 0.0
var _attack := 0.0
var _attackSpeed := 0.0
## factor on the original attack
var _critDamage := 1.0
## the last fire (ms of play)
var _lastFire := 0.0
var _bulletTypes: Array = []
var _buffData: EndlessBossBuffData = null


func _setType(type: int) -> void:
	_type = type


func getType() -> int: return _type


func isPlayer() -> bool:
	return _type == ProtoEnum.endless_boss.ActorType.ActorPlayer


## endless_boss.PlayerConfig / MonsterConfig
func setServerConfig(serverConfig, buffData: EndlessBossBuffData) -> void:
	var hp: float = float(serverConfig.get("hp", 0)) + buffData.getBuffValueInt(ProtoEnum.endless_boss.BuffType.BuffHP)
	_hp = hp
	_maxHP = hp
	_attack = float(serverConfig.get("attack", 0))
	_attackSpeed = float(serverConfig.get("attackSpeed", 0))
	_bulletTypes = serverConfig.get("bulletTypes", [])
	_critDamage = float(serverConfig.get("critDamage", 0))
	setBodyId(int(serverConfig.get("bodyID", 0)))


func setLastFire(lastFire: float) -> void: _lastFire = lastFire
func getHP() -> float: return _hp
func getMaxHP() -> float: return _maxHP
func isFullHP() -> bool: return _hp == _maxHP


func getAttack() -> float:
	var B := ProtoEnum.endless_boss.BuffType
	var attack := _attack
	attack += _buffData.getBuffValueInt(B.BuffAttack)
	attack += attack * _buffData.getBuffValue(B.BuffPercentAttack)
	return attack


func getAttackSpeed() -> float:
	return _attackSpeed


## one bullet type for now (the JS returns the first one when a type is asked)
func getBulletType(bulletType: int = ProtoEnum.endless_boss.BulletType.BulletNone) -> int:
	if _bulletTypes.is_empty():
		return ProtoEnum.endless_boss.BulletType.BulletNone
	if bulletType != ProtoEnum.endless_boss.BulletType.BulletNone:
		return int(_bulletTypes[0])
	return bulletType if bulletType in _bulletTypes else int(_bulletTypes[0])


func hasBullets() -> bool:
	return not _bulletTypes.is_empty()


func getNumBullets() -> int:
	push_warning(LOGTAG + " <getNumBullets> OVERRIDE ME!!!")
	return 0


func getBulletDamage(_type_: int) -> float:
	return getAttack()


func getCritDamage() -> float:
	return _critDamage


func getDamage(isCritical: bool, attackDamageFactor: float = 1) -> float:
	var damage := getAttack() * attackDamageFactor
	if isCritical:
		damage *= getCritDamage()
	return roundf(damage)


func _getFirePoints() -> Array:
	push_warning(LOGTAG + " <_getFirePoints> OVERRIDE ME!!!")
	return []


func getFirePositions() -> Array:
	var points: Array = _getFirePoints()[getNumBullets() - 1]
	var s := EndlessBossUtils.getPlayElementsScale()
	var center: Vector2 = getPosition()
	var rot := getScreenRotation()
	return points.map(func(p): return EndlessBossUtils.getPosWithOffset(center, Vector2(p.x, p.y), rot, s))


func getFireDirection() -> Vector2:
	return EndlessBossUtils.getDirectionByRotation(getScreenRotation())


func canFire(_curTimestamp: float) -> bool:
	return true


func checkFire(curTimestamp: float) -> bool:
	var attackSpeed := getAttackSpeed() * 1000
	if curTimestamp - _lastFire < attackSpeed:
		return false
	_lastFire = curTimestamp
	return true


# ──────────────────────── EndlessBossSkillActorBehavior ────────────────────────

func onSkillCastStart(_skillID: int) -> void: pass
func onSkillCastDone(_skillID: int) -> void: pass
func onSkillActiveStart(_skillID: int) -> void: pass
func onSkillActiveDone(_skillID: int) -> void: pass
func onSkillBackswingStart(_skillID: int) -> void: pass
func onSkillBackswingDone(_skillID: int) -> void: pass
func onSkillCooldownStart(_skillID: int) -> void: pass
func onSkillCooldownDone(_skillID: int) -> void: pass


# ──────────────────────── floating texts ────────────────────────

func _showTxtDamage(damage: float, isCritical: bool) -> void:
	var txt := _showTxtFloatUp("-" + MeowUtils.formatNumber(damage, 13))
	Utility.setTextColor(txt, Color("#FF0000"))
	Utility.setOutline(txt, Color.BLACK, 2)
	if isCritical:
		var crit := TextureRect.new()
		crit.texture = ResMgr.getTexture("endless-boss-play/CRIT.png")
		if crit.texture:
			crit.size = crit.texture.get_size()
		crit.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var w := txt.get_combined_minimum_size().x
		# Cocos (txt.x + txt.width / 2 + crit.width / 2 + 10, 30), centred
		crit.position = Vector2(w * 0.5 + 10, -30 - crit.size.y * 0.5)
		add_child(crit)
		_floatUp(crit, 0.5)


func _showTxtHeal(hpAdd: float) -> void:
	var txt := _showTxtFloatUp("+" + MeowUtils.formatNumber(hpAdd, 13))
	Utility.setTextColor(txt, Color("#00FF00"))
	Utility.setOutline(txt, Color.BLACK, 2)


## ccui.Text(str, default font, 50) at (0, 30), up 80 px and out in 0.5 s
func _showTxtFloatUp(s: String) -> Label:
	var txt := Label.new()
	txt.text = s
	LabelStyle.setFontSize(txt, 50)
	txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(txt)
	txt.size = txt.get_combined_minimum_size()
	txt.position = Vector2(-txt.size.x * 0.5, -30 - txt.size.y * 0.5)
	_floatUp(txt, 0.5)
	return txt


func _floatUp(n: CanvasItem, duration: float) -> void:
	var t := n.create_tween().set_parallel(true)
	t.tween_property(n, "position:y", (n as Control).position.y - 80, duration)
	t.tween_property(n, "modulate:a", 0.0, duration)
	t.chain().tween_callback(n.queue_free)
