## EndlessBossBoss02 — ported from EndlessBossBoss02 in src/game/endless-boss/view/play/EndlessBossMonster.js
## Arlong: Skill01 animations (wind up with the road toward the player, dash, spin with the blade spine sized to
## the spin radius); its bullets aim at the player.
class_name EndlessBossBoss02
extends EndlessBossBoss

var _spineSkill01Blade: EndlessBossSpine = null
var _spineSkill01Road: EndlessBossSpine = null
var _bodyTween: Tween = null


func getScreenRotation() -> float:
	return EndlessBossUtils.getRotationFromTo(getPosition(), _playLayer.getPlayer().getPosition())


func addSkill(skillID: int) -> void:
	super(skillID)
	if skillID != ProtoEnum.endless_boss.SkillType.Skill01:
		return
	var c = EndlessBossConfig.EBSkill.getConfig(skillID)
	if c == null:
		return
	var anims := [_getSpineAnimIdleName(), _getSpineAnimAtkName(), _getSpineAnimHitName()]
	_spineBoss.setAnimationsMix(anims, c.spine.step1, 0.05)
	_spineBoss.setMix(c.spine.step1, c.spine.step1_idle, 0.05)
	_spineBoss.setMix(c.spine.step1_idle, c.spine.step2, 0.05)
	_spineBoss.setMix(c.spine.step2, c.spine.step2_idle, 0.05)
	_spineBoss.setMix(c.spine.step2_idle, c.spine.step3_body, 0.05)
	_spineBoss.setAnimationsMix(c.spine.step3_body, anims, 0.05)
	var nodeSprite: Control = ui("_nodeSprite")
	var center := _nodeSpriteCenter()
	if not _spineSkill01Blade:
		_spineSkill01Blade = EndlessBossSpine.make(_getSpineBossName())
		nodeSprite.add_child(_spineSkill01Blade)
		# Cocos (102, -153) in _nodeSprite
		_spineSkill01Blade.position = center + Vector2(102, 153)
		_spineSkill01Blade.rotation_degrees = 180
		_spineSkill01Blade.visible = false
		_spineSkill01Blade.scale = Vector2.ONE * (float(c.detail.get("spinRadius", 0)) / (float(c.spine.default_radius) * getScale()))
	if not _spineSkill01Road:
		_spineSkill01Road = EndlessBossSpine.make(_getSpineBossName())
		nodeSprite.add_child(_spineSkill01Road)
		nodeSprite.move_child(_spineSkill01Road, 0)
		_spineSkill01Road.position = center
		_spineSkill01Road.rotation_degrees = 180
		_spineSkill01Road.visible = false
		_spineSkill01Road.scale = _spineBoss.scale
		_spineSkill01Road.setAnimation(0, c.spine.road, true)


func _skill01InCycle() -> bool:
	var s = getSkill(ProtoEnum.endless_boss.SkillType.Skill01)
	return s != null and s.isInCycle()


func _canPlayAnimFire() -> bool: return not _skill01InCycle()
func _canPlayAnimIdle() -> bool: return not _skill01InCycle()
func _canPlayAnimCriticalHit() -> bool: return not _skill01InCycle()


func onSkillCastStart(skillID: int) -> void:
	super(skillID)
	playAnimCast()


func onSkillActiveStart(skillID: int) -> void:
	super(skillID)
	playAnimDash()


func onSkillBackswingStart(skillID: int) -> void:
	super(skillID)
	playAnimSpin()


func onSkillCooldownStart(skillID: int) -> void:
	super(skillID)
	_animIdle()


## an animation now, another one after `delay` s (cc.sequence on the spine)
func _thenAnim(delay: float, anim: String, loop: bool) -> void:
	if _bodyTween:
		_bodyTween.kill()
	_bodyTween = _spineBoss.create_tween()
	_bodyTween.tween_interval(delay)
	_bodyTween.tween_callback(func(): _spineBoss.setAnimation(0, anim, loop))


func playAnimCast() -> void:
	var skill01 = getSkill(ProtoEnum.endless_boss.SkillType.Skill01)
	if not skill01 or not skill01.getSkillConfig():
		return
	var c = skill01.getSkillConfig()
	_spineBoss.setTimeScale(2)
	_spineBoss.setAnimation(0, c.spine.step1, false)
	_thenAnim(0.5, c.spine.step1_idle, true)
	_spineSkill01Road.visible = true
	_spineSkill01Road.scale.y = skill01.getDistanceToTargetPosition() / (float(c.spine.default_road_range) * getScale())


func playAnimDash() -> void:
	var skill01 = getSkill(ProtoEnum.endless_boss.SkillType.Skill01)
	if not skill01 or not skill01.getSkillConfig():
		return
	var c = skill01.getSkillConfig()
	_spineBoss.setTimeScale(3)
	_spineBoss.setAnimation(0, c.spine.step2, false)
	_thenAnim(2.0 / 9, c.spine.step2_idle, true)


func playAnimSpin() -> void:
	var skill01 = getSkill(ProtoEnum.endless_boss.SkillType.Skill01)
	if not skill01 or not skill01.getSkillConfig():
		return
	var c = skill01.getSkillConfig()
	if _bodyTween:
		_bodyTween.kill()
	var spinSec: float = skill01.backswingClock.duration / 1000.0
	_spineBoss.setTimeScale(2 / spinSec if spinSec > 0 else 1.0)
	_spineBoss.setAnimation(0, c.spine.step3_body, false)
	_spineSkill01Road.visible = false
	_spineSkill01Blade.visible = true
	_spineSkill01Blade.setTimeScale(2 / spinSec if spinSec > 0 else 1.0)
	_spineSkill01Blade.setAnimation(0, c.spine.step3_blade, false)
	var t := _spineSkill01Blade.create_tween()
	t.tween_interval(spinSec)
	t.tween_callback(func(): _spineSkill01Blade.visible = false)


## the blade's place in the monsters layout (Cocos)
func getHitPosition():
	if not _spineSkill01Blade or not get_parent():
		return null
	var layout := get_parent() as CanvasItem
	var local := layout.get_global_transform().affine_inverse() * _spineSkill01Blade.get_global_transform().origin
	return EndlessBossEntity.fromView(local)


## the road stays on the screen: back along the boss's move since the cast
func updateClock(dt: float) -> void:
	super(dt)
	var skill01 = getSkill(ProtoEnum.endless_boss.SkillType.Skill01)
	if _spineSkill01Road and _spineSkill01Road.visible and skill01 and skill01.getStartPosition() != null \
			and skill01.getTargetPosition() != null:
		var d: float = (getPosition() as Vector2).distance_to(skill01.getStartPosition())
		_spineSkill01Road.position.y = _nodeSpriteCenter().y + d / getScale()
