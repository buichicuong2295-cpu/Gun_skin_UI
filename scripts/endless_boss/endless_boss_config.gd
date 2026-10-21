## EndlessBossConfig — ported from src/game/endless-boss/config/*.js (one inner class per JS config object):
## PlayerConfig (ENDLESS_BOSS_PLAYER_CONFIG), BodyConfig, OrbitConfig, GearConfig, RarityConfig, StatConfig, SkillConfig,
## OrbConfig, OrbOverflowSkillConfig, ChestConfig, BulletConfig, MonsterConfig.
## The server-driven parts (skill timings, overflow skills, orb overflow types) live in static vars, like the JS objects.
class_name EndlessBossConfig
extends RefCounted



## ENDLESS_BOSS_PLAYER_CONFIG
class EBPlayer:
	const SPRITE_SIZE := 170
	const FIRE_POINTS := [
		[{x = 0, y = 0}],
		[{x = -30, y = 0}, {x = 30, y = 0}],
		[{x = -45, y = 0}, {x = 0, y = 45}, {x = 45, y = 0}],
	]


## EndlessBossBodyConfig: id -> circle bodies [{pos: {x, y}, radius}]
class EBBody:
	static var bodies := {}
	static var _initialized := false

	static func initFromFile(file: String) -> void:
		if _initialized:
			return
		var data = JSON.parse_string(FileAccess.get_file_as_string(file))
		initWithData(data)

	static func isInitialized() -> bool: return _initialized

	static func initWithData(data) -> void:
		if not data:
			return
		for datum in data:
			bodies[int(datum.id)] = datum.circleBody
		_initialized = true

	static func getBodyById(bodyId: int):
		return bodies.get(bodyId)


## EndlessBossOrbitConfig: orbit id -> points (logic space, origin bottom-left, y up) from the binary file
class EBOrbit:
	const ORBIT_WIDTH := 1536
	const ORBIT_HEIGHT := 2048
	const DEFAULT_FPS := 30
	static var orbits := {}
	static var _initialized := false

	static func initFromFile(file: String) -> void:
		if _initialized:
			return
		initWithData(FileAccess.get_file_as_bytes(file))

	static func isInitialized() -> bool: return _initialized

	## [u16 id][u32 byte length][f32 x, f32 y]... little endian
	static func initWithData(data: PackedByteArray) -> void:
		if data.is_empty():
			return
		var offsetX := ORBIT_WIDTH * 0.5
		var offsetY := ORBIT_HEIGHT * 0.5
		var off := 0
		while off < data.size():
			var orbitId := data.decode_u16(off)
			off += 2
			var orbitLength := data.decode_u32(off)
			off += 4
			if orbitLength % 4 != 0:
				push_error("[EndlessBossOrbitConfig] orbitLength is wrong")
				return
			var points := PackedVector2Array()
			var byteEnd := off + orbitLength
			while off < byteEnd:
				points.append(Vector2(data.decode_float(off) + offsetX, data.decode_float(off + 4) + offsetY))
				off += 8
			orbits[orbitId] = points
		_initialized = true

	static func getOrbitById(orbitId: int):
		return orbits.get(orbitId)


## ENDLESS_BOSS_GEAR_CONFIG (display order)
class EBGear:
	const GEARS := [
		{type = ProtoEnum.endless_boss.GearType.GearWeapon, name = "weapon", txtName = "txt_weapon", idStart = 60101},
		{type = ProtoEnum.endless_boss.GearType.GearArmor, name = "armor", txtName = "txt_armor", idStart = 60201},
		{type = ProtoEnum.endless_boss.GearType.GearHelmet, name = "helmet", txtName = "txt_helmet", idStart = 60301},
		{type = ProtoEnum.endless_boss.GearType.GearBoots, name = "boots", txtName = "txt_boots", idStart = 60401},
		{type = ProtoEnum.endless_boss.GearType.GearRing, name = "ring", txtName = "txt_ring", idStart = 60501},
		{type = ProtoEnum.endless_boss.GearType.GearNecklace, name = "necklace", txtName = "txt_necklace", idStart = 60601},
	]

	static func getConfig(type: int):
		for g in GEARS:
			if g.type == type:
				return g
		return null

	static func getGameGearTypes() -> Array:
		return GEARS.map(func(g): return g.type)


## ENDLESS_BOSS_RARITY_CONFIG
class EBRarity:
	const RARITIES := [
		{type = ProtoEnum.endless_boss.Rarity.Rarity01, colorTxtType = "#4b4a4a", colorTxtRarity = "#4b4a4a", txtName = "txt_endless_boss_rarity_1",
			imgRateBgr = "endless-boss-payment/chest-rate/slot_name_1.png", imgRateBgr2 = "endless-boss-payment/chest-rate/slot_name_2_1.png"},
		{type = ProtoEnum.endless_boss.Rarity.Rarity02, colorTxtType = "#145d1d", colorTxtRarity = "#145d1d", txtName = "txt_endless_boss_rarity_2",
			imgRateBgr = "endless-boss-payment/chest-rate/slot_name_2.png", imgRateBgr2 = "endless-boss-payment/chest-rate/slot_name_2_2.png"},
		{type = ProtoEnum.endless_boss.Rarity.Rarity03, colorTxtType = "#1e4ac6", colorTxtRarity = "#1e4ac6", txtName = "txt_endless_boss_rarity_3",
			imgRateBgr = "endless-boss-payment/chest-rate/slot_name_3.png", imgRateBgr2 = "endless-boss-payment/chest-rate/slot_name_2_3.png"},
		{type = ProtoEnum.endless_boss.Rarity.Rarity04, colorTxtType = "#4d0e7c", colorTxtRarity = "#4d0e7c", txtName = "txt_endless_boss_rarity_4",
			imgRateBgr = "endless-boss-payment/chest-rate/slot_name_4.png", imgRateBgr2 = "endless-boss-payment/chest-rate/slot_name_2_4.png"},
		{type = ProtoEnum.endless_boss.Rarity.Rarity05, colorTxtType = "#83370c", colorTxtRarity = "#83370c", txtName = "txt_endless_boss_rarity_5",
			imgRateBgr = "endless-boss-payment/chest-rate/slot_name_5.png", imgRateBgr2 = "endless-boss-payment/chest-rate/slot_name_2_5.png"},
		{type = ProtoEnum.endless_boss.Rarity.Rarity06, colorTxtType = "#6c0404", colorTxtRarity = "#6c0404", txtName = "txt_endless_boss_rarity_6",
			imgRateBgr = "endless-boss-payment/chest-rate/slot_name_6.png", imgRateBgr2 = "endless-boss-payment/chest-rate/slot_name_2_6.png"},
		{type = ProtoEnum.endless_boss.Rarity.Rarity07, colorTxtType = "#724511", colorTxtRarity = "#724511", txtName = "txt_endless_boss_rarity_7",
			imgRateBgr = "endless-boss-payment/chest-rate/slot_name_7.png", imgRateBgr2 = "endless-boss-payment/chest-rate/slot_name_2_7.png"},
		{type = ProtoEnum.endless_boss.Rarity.Rarity08, colorTxtType = "#c30077", colorTxtRarity = "#c30077", txtName = "txt_endless_boss_rarity_8",
			imgRateBgr = "endless-boss-payment/chest-rate/slot_name_8.png", imgRateBgr2 = "endless-boss-payment/chest-rate/slot_name_2_8.png"},
	]

	static func getConfig(type: int):
		for r in RARITIES:
			if r.type == type:
				return r
		return null


## ENDLESS_BOSS_STAT_CONFIG (display order; the first entry is the max level line)
class EBStat:
	const AT := ItemConstants.ATTRIBUTE_TYPE
	const STATS := [
		{isMaxLevel = true, name = "max_level"},
		{type = ProtoEnum.endless_boss.BuffType.BuffAttack, name = "attack", img = "endless-boss-equip/total-stat/icon_attack.png",
			attributeType = AT.ENDLESS_BOSS_ATTACK},
		{type = ProtoEnum.endless_boss.BuffType.BuffPercentAttack, name = "percent_attack", img = "endless-boss-equip/total-stat/icon_attackratio.png",
			attributeType = AT.ENDLESS_BOSS_PERCENT_ATTACK},
		{type = ProtoEnum.endless_boss.BuffType.BuffHP, name = "hp", img = "endless-boss-equip/total-stat/icon_HP.png",
			attributeType = AT.ENDLESS_BOSS_HP},
		{type = ProtoEnum.endless_boss.BuffType.BuffAttackSpeed, name = "attack_speed", img = "endless-boss-equip/total-stat/icon_attackspeed.png",
			attributeType = AT.ENDLESS_BOSS_ATTACK_SPEED},
		{type = ProtoEnum.endless_boss.BuffType.BuffMovementSpeed, name = "movement_speed", img = "endless-boss-equip/total-stat/icon_movingspeed.png",
			attributeType = AT.ENDLESS_BOSS_MOVEMENT_SPEED},
		{type = ProtoEnum.endless_boss.BuffType.BuffCritChance, name = "crit_chance", img = "endless-boss-equip/total-stat/icon_dmgcrit.png",
			attributeType = AT.ENDLESS_BOSS_CRIT_CHANCE},
		{type = ProtoEnum.endless_boss.BuffType.BuffCritDamage, name = "crit_damage", img = "endless-boss-equip/total-stat/icon_critattack.png",
			attributeType = AT.ENDLESS_BOSS_CRIT_DAMAGE},
		{type = ProtoEnum.endless_boss.BuffType.BuffDamageReduction, name = "damage_reduction", img = "endless-boss-equip/total-stat/icon_dmgreduce.png",
			attributeType = AT.ENDLESS_BOSS_DAMAGE_REDUCTION},
	]

	static func getConfigs() -> Array:
		return STATS.filter(func(s): return s.has("type"))

	static func getConfig(type: int):
		for s in STATS:
			if s.get("type", -1) == type:
				return s
		return null

	static func getConfigIdx(type: int) -> int:
		for i in STATS.size():
			if STATS[i].get("type", -1) == type:
				return i
		return -1

	static func getMaxLevelConfig():
		for s in STATS:
			if s.get("isMaxLevel", false):
				return s
		return null

	static func getConfigByAttributeType(attributeType: int):
		for s in STATS:
			if s.get("attributeType", -1) == attributeType:
				return s
		return null


## ENDLESS_BOSS_SKILL_CONFIG: client art / sounds + the server timings and detail (updateServerConfig)
class EBSkill:
	static var SKILLS := [
		{id = ProtoEnum.endless_boss.SkillType.Skill01, bulletType = null,
			spine = {step1 = "skill_step1", step1_idle = "skill_step1_charge", step2 = "skill_step2", step2_idle = "skill_step2_dash",
				step3_body = "skill_step3_body", step3_blade = "skill_step3_blade", road = "fx_road", default_radius = 750,
				default_road_range = 1000},
			sound = {cast = SoundEffects.endless_boss_boss_arlong_gong_skill, dash = SoundEffects.endless_boss_boss_arlong_luot,
				spin = SoundEffects.endless_boss_boss_arlong_xoay_dao},
			castTime = 0, activeTime = 0, backswingTime = 0, cooldownTime = 0, detail = {}},
		{id = ProtoEnum.endless_boss.SkillType.Skill02, bulletType = ProtoEnum.endless_boss.BulletType.BulletNormal,
			sound = {shoot = SoundEffects.endless_boss_boss_octopus_shoot_3},
			castTime = 0, activeTime = 0, backswingTime = 0, cooldownTime = 0, detail = {}},
		{id = ProtoEnum.endless_boss.SkillType.Skill03, bulletType = ProtoEnum.endless_boss.BulletType.BulletBounce,
			spine = {step1 = "skill_step1", step1_idle = "skill_step1_charge", step2 = "skill_step2",
				road_atlas = Res.spine_endless_boss_ingame_boss3_fx_road, road = "animation", default_radius = 750,
				default_road_range = 500},
			sound = {},
			castTime = 0, activeTime = 0, backswingTime = 0, cooldownTime = 0, detail = {}},
	]

	## SkillConfig[] from the stage config
	static func updateServerConfig(skills: Array) -> void:
		for skill in skills:
			var config = getConfig(skill.type)
			if config == null:
				push_warning("[EndlessBossSkillConfig] <updateServerConfig> skill config not found %s" % skill.type)
				continue
			config.castTime = skill.castTime
			config.activeTime = skill.activeTime
			config.backswingTime = skill.backswingTime
			config.cooldownTime = skill.cooldownTime
			for k in ["skill01", "skill02", "skill03"]:
				if skill.get(k):
					config.detail = skill[k]

	static func getConfig(id: int):
		for s in SKILLS:
			if s.id == id:
				return s
		return null


## ENDLESS_BOSS_ORB_CONFIG
class EBOrb:
	static var ORBS := [
		{type = ProtoEnum.endless_boss.OrbType.OrbAttack, img = "endless-boss-play/orb_atk.png", txtName = "txt_orb_attack",
			txtDesc = "txt_orb_attack_desc", txtDescLv0 = "txt_orb_attack_desc_lv0", overflowSkill = ProtoEnum.endless_boss.OrbOverflowSkillType.None},
		{type = ProtoEnum.endless_boss.OrbType.OrbAttackSpeed, img = "endless-boss-play/orb_atk_speed.png", txtName = "txt_orb_attack_speed",
			txtDesc = "txt_orb_attack_speed_desc", txtDescLv0 = "txt_orb_attack_speed_desc_lv0", overflowSkill = ProtoEnum.endless_boss.OrbOverflowSkillType.None},
		{type = ProtoEnum.endless_boss.OrbType.OrbMoreBullet, img = "endless-boss-play/orb_more_bullet.png", txtName = "txt_orb_more_bullet",
			txtDesc = "txt_orb_more_bullet_desc", txtDescLv0 = "txt_orb_more_bullet_desc_lv0", overflowSkill = ProtoEnum.endless_boss.OrbOverflowSkillType.None},
		{type = ProtoEnum.endless_boss.OrbType.OrbHeal, img = "endless-boss-play/orb_heal.png", txtName = "txt_orb_heal",
			txtDesc = "txt_orb_heal_desc", txtDescLv0 = "txt_orb_heal_desc", overflowSkill = ProtoEnum.endless_boss.OrbOverflowSkillType.None},
		{type = ProtoEnum.endless_boss.OrbType.OrbCritChance, img = "endless-boss-play/orb_crit_chance.png", txtName = "txt_orb_crit_chance",
			txtDesc = "txt_orb_crit_chance_desc", txtDescLv0 = "txt_orb_crit_chance_desc_lv0", overflowSkill = ProtoEnum.endless_boss.OrbOverflowSkillType.None},
		{type = ProtoEnum.endless_boss.OrbType.OrbCritDamage, img = "endless-boss-play/orb_crit_damage.png", txtName = "txt_orb_crit_damage",
			txtDesc = "txt_orb_crit_damage_desc", txtDescLv0 = "txt_orb_crit_damage_desc_lv0", overflowSkill = ProtoEnum.endless_boss.OrbOverflowSkillType.None},
		{type = ProtoEnum.endless_boss.OrbType.OrbV2Attack, img = "endless-boss-play/orb_atk_v2.png", imgSkill = "endless-boss-play/orb_skill_laser.png",
			txtName = "txt_orb_atk_v2", txtDesc = "txt_orb_atk_v2_desc", txtDescLv0 = "txt_orb_atk_v2_desc_lv0",
			overflowSkill = ProtoEnum.endless_boss.OrbOverflowSkillType.None},
		{type = ProtoEnum.endless_boss.OrbType.OrbV2Defense, img = "endless-boss-play/orb_def_v2.png", imgSkill = "endless-boss-play/orb_skill_shield.png",
			txtName = "txt_orb_def_v2", txtDesc = "txt_orb_def_v2_desc", txtDescLv0 = "txt_orb_def_v2_desc_lv0",
			overflowSkill = ProtoEnum.endless_boss.OrbOverflowSkillType.None},
		{type = ProtoEnum.endless_boss.OrbType.OrbV2Power, img = "endless-boss-play/orb_crit_v2.png", imgSkill = "endless-boss-play/orb_skill_chain.png",
			txtName = "txt_orb_power_v2", txtDesc = "txt_orb_power_v2_desc", txtDescLv0 = "txt_orb_power_v2_desc_lv0",
			overflowSkill = ProtoEnum.endless_boss.OrbOverflowSkillType.None},
	]

	static func isHealOrb(orbType: int) -> bool:
		return orbType == ProtoEnum.endless_boss.OrbType.OrbHeal or orbType == ProtoEnum.endless_boss.OrbType.OrbV2Defense

	## OrbConfig[] from the stage config (the JS writes `overflowSkillType` here)
	static func updateOverflowSkillConfig(orbServerConfigs: Array) -> void:
		for orb in orbServerConfigs:
			var clientConfig = getConfig(orb.type)
			if clientConfig != null:
				clientConfig.overflowSkillType = orb.overflowSkillType

	## (the JS compares `overflowSkill`, which stays None: kept as is)
	static func getOrbTypeByOverflowSkill(overflowSkillType: int) -> int:
		for orb in ORBS:
			if orb.overflowSkill == overflowSkillType:
				return orb.type
		return 0

	static func getConfig(type: int):
		for o in ORBS:
			if o.type == type:
				return o
		return null


## ENDLESS_BOSS_ORB_OVERFLOW_SKILL_CONFIG: skill duration + detail from the server
class EBOrbOverflowSkill:
	static var SKILLS := [
		{id = ProtoEnum.endless_boss.OrbOverflowSkillType.LaserBullet, duration = 0, detail = null},
		{id = ProtoEnum.endless_boss.OrbOverflowSkillType.ChainBullet, duration = 0, detail = null},
		{id = ProtoEnum.endless_boss.OrbOverflowSkillType.ExtraShield, duration = 0, detail = null},
		{id = ProtoEnum.endless_boss.OrbOverflowSkillType.LaserChainCombine, duration = 0, detail = null},
	]

	## OrbOverflowSkillConfig[]: skillType + one of the detail configs
	static func updateServerConfig(serverConfigs: Array) -> void:
		for serverConfig in serverConfigs:
			var clientConfig = getConfig(serverConfig.skillType)
			if clientConfig == null:
				continue
			clientConfig.duration = serverConfig.skillDuration
			for k in ["laserBulletConfig", "chainBulletConfig", "extraShieldConfig", "laserChainCombineConfig"]:
				if serverConfig.get(k):
					clientConfig.detail = serverConfig[k]
					break

	static func getConfig(skillType: int):
		for s in SKILLS:
			if s.id == skillType:
				return s
		return null


## ENDLESS_BOSS_CHEST_CONFIG (60051..60057 old chests, 60061..60067 gacha chests)
class EBChest:
	const _P := "endless-boss-payment/new-chest/"
	const CHESTS := [
		{txtName = "txt_endless_boss_chest_1", id = 60051, img = _P + "wood_chest.png", img_light = _P + "wood_chest_light.png",
			spine = {idle = "wood_Idle", open = "wood"}},
		{txtName = "txt_endless_boss_chest_2", id = 60052, img = _P + "bronze_chest.png", img_light = _P + "bronze_chest_light.png",
			spine = {idle = "copper_Idle", open = "copper"}},
		{txtName = "txt_endless_boss_chest_3", id = 60053, img = _P + "silver_chest.png", img_light = _P + "silver_chest_light.png",
			spine = {idle = "silver_Idle", open = "silver"}},
		{txtName = "txt_endless_boss_chest_4", id = 60054, img = _P + "silver_chest.png", img_light = _P + "silver_chest_light.png"},
		{txtName = "txt_endless_boss_chest_5", id = 60055, img = _P + "silver_chest.png", img_light = _P + "silver_chest_light.png"},
		{txtName = "txt_endless_boss_chest_6", id = 60056, img = _P + "silver_chest.png", img_light = _P + "silver_chest_light.png"},
		{txtName = "txt_endless_boss_chest_7", id = 60057, img = _P + "silver_chest.png", img_light = _P + "silver_chest_light.png"},
		{txtName = "txt_endless_boss_chest_1", id = 60061, img = _P + "wood_chest.png", img_light = _P + "wood_chest_light.png",
			spine = {idle = "wood_Idle", open = "wood"}},
		{txtName = "txt_endless_boss_chest_2", id = 60062, img = _P + "bronze_chest.png", img_light = _P + "bronze_chest_light.png",
			spine = {idle = "copper_Idle", open = "copper"}},
		{txtName = "txt_endless_boss_chest_3", id = 60063, img = _P + "silver_chest.png", img_light = _P + "silver_chest_light.png",
			spine = {idle = "silver_Idle", open = "silver"}},
		{txtName = "txt_endless_boss_chest_4", id = 60064, img = _P + "silver_chest.png", img_light = _P + "silver_chest_light.png",
			spine = {idle = "silver_Idle", open = "silver"}},
		{txtName = "txt_endless_boss_chest_5", id = 60065, img = _P + "silver_chest.png", img_light = _P + "silver_chest_light.png",
			spine = {idle = "silver_Idle", open = "silver"}},
		{txtName = "txt_endless_boss_chest_6", id = 60066, img = _P + "silver_chest.png", img_light = _P + "silver_chest_light.png",
			spine = {idle = "silver_Idle", open = "silver"}},
		{txtName = "txt_endless_boss_chest_7", id = 60067, img = _P + "silver_chest.png", img_light = _P + "silver_chest_light.png",
			spine = {idle = "silver_Idle", open = "silver"}},
	]

	static func getConfig(id: int):
		for c in CHESTS:
			if c.id == id:
				return c
		return null

	static func isNewChest(id: int) -> bool:
		return id >= 60061 and id <= 60067


## ENDLESS_BOSS_BULLET_CONFIG: art per (from actor, bullet type); `frames` built like initBulletConfigs
class EBBullet:
	static var BULLETS := EndlessBossConfig._init_frames([
		{from = ProtoEnum.endless_boss.ActorType.ActorPlayer, type = ProtoEnum.endless_boss.BulletType.BulletNormal,
			frameConfig = {prefix = "endless-boss-play/bullet/player/bullet_01", frameCount = 1, numberPartLen = 0},
			animDelay = 0.06, scale = 1.0},
		{from = ProtoEnum.endless_boss.ActorType.MonsterBoss1, type = ProtoEnum.endless_boss.BulletType.BulletNormal,
			frameConfig = {prefix = "endless-boss-play/bullet/boss/bullet_01", frameCount = 1, numberPartLen = 0},
			animDelay = 0.06, scale = 0.8},
		{from = ProtoEnum.endless_boss.ActorType.MonsterBoss2, type = ProtoEnum.endless_boss.BulletType.BulletNormal,
			frameConfig = {prefix = "endless-boss-play/bullet/boss/bullet_02", frameCount = 1, numberPartLen = 0},
			animDelay = 0.06, scale = 1.0},
		{from = ProtoEnum.endless_boss.ActorType.MonsterBoss3, type = ProtoEnum.endless_boss.BulletType.BulletLinearStream,
			spine = {atlas = Res.spine_endless_boss_ingame_boss3_bullet, animation = "animation"}, scale = 1.0, removeOnHit = false},
		{from = ProtoEnum.endless_boss.ActorType.MonsterBoss3, type = ProtoEnum.endless_boss.BulletType.BulletBounce,
			spine = {atlas = Res.spine_endless_boss_ingame_boss3_bullet_skill, animation = "animation"}, scale = 1.0, removeOnHit = false},
		{from = ProtoEnum.endless_boss.ActorType.ActorPlayer, type = ProtoEnum.endless_boss.BulletType.BulletLaser,
			frameConfig = {prefix = "endless-boss-play/bullet/player/bullet_01", frameCount = 1, numberPartLen = 0},
			animDelay = 0.06, scale = 1.0},
		{from = ProtoEnum.endless_boss.ActorType.ActorPlayer, type = ProtoEnum.endless_boss.BulletType.BulletChain,
			frameConfig = {prefix = "endless-boss-play/bullet/player/bullet_02", frameCount = 1, numberPartLen = 0},
			animDelay = 0.06, scale = 1.0},
		{from = ProtoEnum.endless_boss.ActorType.ActorPlayer, type = ProtoEnum.endless_boss.BulletType.BulletLaserChain,
			frameConfig = {prefix = "endless-boss-play/bullet/player/bullet_02", frameCount = 1, numberPartLen = 0},
			animDelay = 0.06, scale = 1.0},
	], 0)

	static func getConfig(from: int, type: int):
		for b in BULLETS:
			if b.from == from and b.type == type:
				return b
		return null

	## BulletConfig[] from the stage config
	static func getServerConfig(serverConfigs: Array, from: int, type: int):
		for c in serverConfigs:
			if c.from == from and c.type == type:
				return c
		return null

	static func checkBulletGroupWithType(bulletGroup, type: int) -> bool:
		return bulletGroup != null and bulletGroup.getType() == type

	static func isIgnoreCreateAndUpdate(type: int) -> bool:
		return type in [ProtoEnum.endless_boss.BulletType.BulletLaser, ProtoEnum.endless_boss.BulletType.BulletLaserChain]


## frames from frameConfig: prefix + zero padded number (numberPartLen digits) + ".png"
static func _init_frames(configs: Array, defaultLen: int) -> Array:
	for config in configs:
		var fc = config.get("frameConfig")
		if fc == null:
			continue
		var numberPartLen: int = fc.get("numberPartLen", defaultLen)
		if numberPartLen == 0 and defaultLen > 0 and not fc.has("numberPartLen"):
			numberPartLen = defaultLen
		var step: int = fc.get("step", 1)
		var start: int = fc.get("start", 0)
		var frames := []
		for i in int(fc.get("frameCount", 1)):
			var number := str(start + i * step)
			number = ("0".repeat(numberPartLen) + number).right(numberPartLen) if numberPartLen > 0 else ""
			frames.append(fc.prefix + number + ".png")
		config.frames = frames
	return configs


## ENDLESS_BOSS_MONSTER_CONFIG
class EBMonster:
	static var MONSTERS := [
		{type = ProtoEnum.endless_boss.ActorType.Monster1, atlas = Res.spine_nemo_fish_atlas, adjustSpine = {position = {x = 0, y = -20}}},
		{type = ProtoEnum.endless_boss.ActorType.Monster2, atlas = Res.spine_puffer_fish_atlas},
		{type = ProtoEnum.endless_boss.ActorType.Monster3, atlas = Res.spine_cuttle_fish_atlas},
		{type = ProtoEnum.endless_boss.ActorType.Monster4, atlas = Res.spine_bird_fish_atlas, adjustSpine = {position = {x = 0, y = 20}}},
		{type = ProtoEnum.endless_boss.ActorType.Monster5, atlas = Res.spine_lantern_fish_atlas},
		{type = ProtoEnum.endless_boss.ActorType.Monster6, atlas = Res.spine_blue_long_fish_atlas, adjustSpine = {position = {x = 0, y = 30}}},
		{type = ProtoEnum.endless_boss.ActorType.Monster7, atlas = Res.spine_turtle_atlas},
		{type = ProtoEnum.endless_boss.ActorType.Monster8, atlas = Res.spine_star_fish_default_atlas},
		{type = ProtoEnum.endless_boss.ActorType.Monster9, atlas = Res.spine_ca_ten_lua_default_atlas},
		{type = ProtoEnum.endless_boss.ActorType.Monster10, atlas = Res.spine_ca_duoi_default_atlas},
		{type = ProtoEnum.endless_boss.ActorType.Monster11, atlas = Res.spine_red_mermaid_default_atlas},
		{type = ProtoEnum.endless_boss.ActorType.Monster12, atlas = Res.spine_pink_mermaid_default_atlas},
		{type = ProtoEnum.endless_boss.ActorType.Monster13, atlas = Res.spine_student_mermaid_default_atlas},
		{type = ProtoEnum.endless_boss.ActorType.Monster14, atlas = Res.spine_ca_den_pin_default_atlas},
		# boss octopus
		{type = ProtoEnum.endless_boss.ActorType.MonsterBoss1, firePoints = [[{x = 0, y = 0}]], isLimitTopOffset = true, defaultSpeed = 150,
			spine = {ingame = Res.spine_endless_boss_ingame_boss_octopus, lobby = Res.spine_endless_boss_lobby_boss_octopus,
				scale = 0.7, atk_name = "atk", idle_name = "idle", hit_name = "hit", defeat_name = "defeat", atk_duration = 0.2},
			sound = {dead = SoundEffects.endless_boss_boss_octopus_dead},
			defaultPhases = [{hpPercent = 0, attackBonus = 0, attackSpeedBonus = 0, skillIndices = [0]}]},
		# boss arlong
		{type = ProtoEnum.endless_boss.ActorType.MonsterBoss2, firePoints = [[{x = 0, y = 0}]], isLimitTopOffset = false, defaultSpeed = 300,
			spine = {ingame = Res.spine_endless_boss_ingame_boss_arlong, lobby = Res.spine_endless_boss_lobby_boss_arlong,
				scale = 0.45, atk_name = "atk", idle_name = "idle", hit_name = "hit", defeat_name = "defeat", walk_name = "walk",
				fx_road_name = "fx_road", atk_duration = 0.2},
			sound = {dead = SoundEffects.endless_boss_boss_arlong_dead},
			defaultPhases = [{hpPercent = 0, attackBonus = 0, attackSpeedBonus = 0, skillIndices = [0]}]},
		# boss 3 (crab)
		{type = ProtoEnum.endless_boss.ActorType.MonsterBoss3, firePoints = [[{x = 0, y = 60}]], isLimitTopOffset = true, defaultSpeed = 150,
			spine = {ingame = Res.spine_endless_boss_ingame_boss3, lobby = Res.spine_endless_boss_lobby_boss3,
				scale = 0.7, atk_name = "atk", idle_name = "idle", hit_name = "hit", defeat_name = "defeat", atk_duration = 0.7},
			sound = {dead = SoundEffects.endless_boss_boss3_dead},
			phaseTransitionTime = 1, phaseSkinDelay = 0.2, phaseTransitionAnims = ["level_up", "level_up"],
			phaseSkins = ["lv1", "lv2", "lv3"],
			defaultPhases = [
				{hpPercent = 0.8, attackBonus = 0, attackSpeedBonus = 0, skillIndices = [0]},
				{hpPercent = 0.4, attackBonus = 0.2, attackSpeedBonus = 0.2, skillIndices = [0, 1]},
				{hpPercent = 0, attackBonus = 0.5, attackSpeedBonus = 0.5, skillIndices = [0, 1, 2]},
			]},
	]
	const BOSS_TYPES := [ProtoEnum.endless_boss.ActorType.MonsterBoss1, ProtoEnum.endless_boss.ActorType.MonsterBoss2, ProtoEnum.endless_boss.ActorType.MonsterBoss3]

	static func getConfig(type: int):
		for m in MONSTERS:
			if m.type == type:
				return m
		return null

	static func isBoss(type: int) -> bool:
		return type in BOSS_TYPES
