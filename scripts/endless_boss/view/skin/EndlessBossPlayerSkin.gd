## EndlessBossPlayerSkin — ported from src/game/endless-boss/view/skin/EndlessBossPlayerSkin.js
## The player's look in the boss mode: the gun skin (default = the boss mode character, -31) and the wings; in the
## play the skin turns to face up, is scaled to SPRITE_SIZE, shoots and flashes red when hit.
## The default skin (-31) is not in gun_skin_config.json: it is built from its GUN_SKIN_CONFIGS entry here
## (atlas ingame_player_default, idle "idle", shoot "attack", time scale 2.5, mix 0.1).
class_name EndlessBossPlayerSkin
extends BaseNode

const DEFAULT_SKIN := ItemConstants.ITEM_ID.ENDLESS_BOSS_DEFAULT_SKIN

var _gunSkin: Node2D = null
## the default skin spine (when _gunSkin is the boss mode character)
var _defaultSpine: EventSpine = null
var _wings: Node2D = null
var _isIngame := false
var _gunSkinID := -999
var _wingsID := -1
var _allowShootAnim := false
var _hitTween: Tween = null


static func adoptFrom(placeholder: Control) -> EndlessBossPlayerSkin:
	var s := EndlessBossPlayerSkin.new()
	EventUiUtils.adopt(s, placeholder)
	return s


static func create() -> EndlessBossPlayerSkin:
	var s := EndlessBossPlayerSkin.new()
	s.syncAllChild(Ccs.EndlessBossPlayerSkin)
	return s


func setIsIngame(v: bool) -> void: _isIngame = v


func setSkins(skinIDs: Array) -> void:
	var gunSkinID := -1
	var wingsID := -1
	var im := ItemsManager.getInstance()
	for skinID in skinIDs:
		var c := im.getItemConfig(int(skinID))
		if not c:
			continue
		if c.getCategory() == ItemConstants.CATEGORY.GUN_SKIN:
			gunSkinID = int(skinID)
		elif c.getCategory() == ItemConstants.CATEGORY.WING:
			wingsID = int(skinID)
	setGunSkin(gunSkinID)
	setWings(wingsID)


func setGunSkin(skinID: int) -> void:
	if skinID < 0:
		skinID = DEFAULT_SKIN
	if skinID == _gunSkinID and is_instance_valid(_gunSkin):
		return
	_gunSkinID = skinID
	if is_instance_valid(_gunSkin):
		_gunSkin.queue_free()
	_gunSkin = null
	_defaultSpine = null
	if skinID == DEFAULT_SKIN or not GunSkin.has(skinID):
		_defaultSpine = EventSpine.create(Res.spine_endless_boss_ingame_player_default, "idle", true)
		_defaultSpine.setCompleteListener(func(a):
			if a == "attack":
				_defaultSpine.setAnimation(0, "idle", true)
				_allowShootAnim = true)
		_gunSkin = _defaultSpine
	else:
		var config := ItemsManager.getInstance().getItemConfig(skinID)
		var superMode := 0
		if config:
			for a in config.getAttributes():
				if a.type == ItemConstants.ATTRIBUTE_TYPE.SECRET_SKIN:
					superMode = 2
			if superMode == 0 and EndlessBossUtils.isEternalConfig(config):
				superMode = 1
		_gunSkin = GunSkin.create(skinID, 0, superMode)
		# UIUtils.alignCenter(getSpriteObject()): the sprite at the skin's origin, not at its gun base place
		if _gunSkin and is_instance_valid(_gunSkin._spine):
			_gunSkin._spine.position = Vector2.ZERO
	if not _gunSkin:
		return
	if _isIngame:
		var rotation := 180.0
		var scaleFactor := 1.0
		if skinID == DEFAULT_SKIN:
			rotation = 0
			scaleFactor = 0.7
			var bubble := EventSpine.create(Res.spine_endless_boss_ingame_player_bubble, "idle", true)
			bubble.position = Vector2(0, -20)
			_gunSkin.add_child(bubble)
		# on the sprite object (the gun skin's spine: its room rotation -90 / scale replaced, not multiplied):
		# setScale(1), then its bounding width -> SPRITE_SIZE
		var sprite := _getGunSkinSpriteObject()
		sprite.rotation_degrees = rotation
		sprite.scale = Vector2.ONE
		var w := _skinWidth()
		sprite.scale = Vector2.ONE * (EndlessBossConfig.EBPlayer.SPRITE_SIZE / w * scaleFactor if w > 0 else scaleFactor)
	else:
		# the sprite object upright (the room's -90 replaced); the royal gun 50 px up
		var sprite := _getGunSkinSpriteObject()
		sprite.rotation_degrees = 0
		if skinID == ItemConstants.ITEM_ID.ROYAL_GUN_SKIN:
			sprite.position.y = -50
	_allowShootAnim = true
	(ui("_nodeGunSkin") as Control).add_child(_gunSkin)


## _gunSkinSpriteObject: the GunSkin's spine, or the default skin spine
func _getGunSkinSpriteObject() -> Node2D:
	if _gunSkin is GunSkin and is_instance_valid((_gunSkin as GunSkin)._spine):
		return (_gunSkin as GunSkin)._spine
	return _gunSkin


## the sprite object's bounding width at scale 1 (the skeleton's bounds)
func _skinWidth() -> float:
	var sp: SpineSprite = null
	if _gunSkin is GunSkin:
		sp = (_gunSkin as GunSkin)._spine
	elif _defaultSpine:
		sp = _defaultSpine.getSprite()
	if is_instance_valid(sp) and sp.get_skeleton():
		var b := sp.get_skeleton().get_bounds()
		if b.size.x > 0:
			return b.size.x
	return EndlessBossConfig.EBPlayer.SPRITE_SIZE


func setWings(skinID: int) -> void:
	if skinID == _wingsID and is_instance_valid(_wings):
		return
	_wingsID = skinID
	if is_instance_valid(_wings):
		_wings.queue_free()
	_wings = null
	if skinID > 0:
		_wings = Wings.create(skinID)
	if not _wings:
		return
	# scale 0.6 with y mirrored
	Wings.setWingRotation(_wings, skinID, 180 if _isIngame else 0)
	_wings.scale = Vector2(0.6, -0.6)
	Wings.adjustPosEndlessBoss(_wings, skinID)
	(ui("_nodeWings") as Control).add_child(_wings)


func animFire() -> void:
	if not is_instance_valid(_gunSkin) or not _allowShootAnim:
		return
	_allowShootAnim = false
	if _gunSkin is GunSkin:
		(_gunSkin as GunSkin).playAnimShoot()
		_allowShootAnim = true
	elif _defaultSpine:
		_defaultSpine.getSprite().get_animation_state().set_time_scale(2.5)
		_defaultSpine.setAnimation(0, "attack", false)


## ActionUtils.beHitAction: red flash for `duration`
func showShadowRed(duration: float) -> void:
	if not is_instance_valid(_gunSkin):
		return
	resetColor()
	if _hitTween:
		_hitTween.kill()
	# tint by (0x7F - 255, -255, -255) + fade to 220, then back
	_hitTween = _gunSkin.create_tween()
	_hitTween.tween_property(_gunSkin, "modulate", Color(0x7F / 255.0, 0, 0, 220 / 255.0), duration)
	_hitTween.tween_property(_gunSkin, "modulate", Color.WHITE, duration)
	_hitTween.tween_callback(resetColor)


func resetColor() -> void:
	if is_instance_valid(_gunSkin):
		_gunSkin.modulate = Color.WHITE


## getContentSize().height of the sprite object (an sp.SkeletonAnimation): only cocos2d-html5 sets it (to the skeleton
## data's height); the native spine runtime never does, so it is 0 there. The boss mode only runs native (its orbits
## load with jsb.fileUtils): the laser point stays at the skin's origin, where the laser beam starts (FIRE_POINTS[0])
func getGunSkinHeight() -> float:
	return 0.0
