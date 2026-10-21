## EffectSummonBoss (EffectSummonLion.js): the summon spine (x1.5 speed) in the middle with a dark board for me,
## small at the seat for the others, the roar; gone after 1.2 s.
## ItemSummonBoss limits: LIMIT_USING_PER_WAVE (item val2) uses a wave, reset on a new wave.
class_name EffectSummonBoss
extends RoomSkillEffect

static var CURRENT_USING := 0


## LIMIT_USING_PER_WAVE: the summon item's val2 (ITEM_CONSTANT_INFO), 1 by default
static func getLimitPerWave() -> int:
	var inv := LobbyModule.getInstance().getInventoryItem(ItemConstants.ITEM_ID.SUMMON_BOSS)
	return int(inv.get("val2", 1)) if not inv.is_empty() else 1


## LIMIT_USING_PER_DAY: the summon item's val3, 1 by default
static func getLimitPerDay() -> int:
	var inv := LobbyModule.getInstance().getInventoryItem(ItemConstants.ITEM_ID.SUMMON_BOSS)
	return int(inv.get("val3", 1)) if not inv.is_empty() else 1


static func checkCanUse() -> bool:
	return CURRENT_USING < getLimitPerWave()


static func create(p_room: RoomScene, p_user: GuiUserInRoom) -> EffectSummonBoss:
	var e := EffectSummonBoss.new(p_room, p_user)
	e.name = "EffectSummonBoss"
	p_room.addSkillEffect(e)
	e.play()
	return e


func play() -> void:
	var isMe := user.isMine
	var bgr := addBlackLayer(180)
	bgr.visible = isMe
	var root := addRoot(effectPos(), 1.0 if isMe else 0.4)
	var spine := SpineUtils.createFromAtlas(Res.spine_summon_lion_atlas)
	if spine:
		spine.name = "_spine"
		root.add_child(spine)
		spine.get_animation_state().set_time_scale(1.5)
		spine.get_animation_state().set_animation("animation", false, 0)
	var t := create_tween()
	t.tween_interval(1.2)
	t.tween_property(self, "modulate:a", 0.0, 0.2)
	t.tween_callback(queue_free)
	Sound.playSoundEffect(SoundEffects.roar)
