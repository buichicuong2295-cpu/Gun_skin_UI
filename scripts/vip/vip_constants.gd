## VipConstants — ported from src/game/vip/VipConstants.js
## VIP packs (Gold / Platinum / Diamond), their bitmaps, benefit types, daily gift types.
class_name VipConstants
extends RefCounted

## VIP_BITMAP
const BITMAP_GOLD := 1
const BITMAP_PLATINUM := 2
const BITMAP_DIAMOND := 4

## TYPE
const TYPE_NONE := 0
const TYPE_GOLD := 1
const TYPE_PLATINUM := 2
const TYPE_DIAMOND := 3

## BENEFIT_TYPE
const BENEFIT_NONE := 0
const BENEFIT_QUEST_BONUS := 1
const BENEFIT_DAILY_BONUS := 2
const BENEFIT_SHELL_BONUS := 3
const BENEFIT_PAYMENT_BONUS := 4
const BENEFIT_AVATAR_FRAME := 5
const BENEFIT_NEXT_EXTENSION := 6
const BENEFIT_VIP_ROOM := 7
const BENEFIT_SUPER_MODE_BOOSTER := 8
const BENEFIT_VIP_ROOM_ROYAL := 9
const BENEFIT_VIP_COUPON := 10

## GIFT_TYPE (the daily gift the player selects)
const GIFT_GOLD := -100
const GIFT_DIAMOND := -200
const GIFT_ITEM := -300

## PAYMENT_CONFIG channels (shop not ported yet)
const CHANNEL_ZING := 3
const CHANNEL_IAP_GOOGLE := 5
const CHANNEL_IAP_APPLE := 6

const BITMAP_BY_TYPE := {TYPE_GOLD: BITMAP_GOLD, TYPE_PLATINUM: BITMAP_PLATINUM, TYPE_DIAMOND: BITMAP_DIAMOND}


static func getBitmapByType(type: int) -> int:
	return BITMAP_BY_TYPE.get(type, 0)


## the payment channels the coupon's instant bonus applies to (server list, else IAP Google / Apple + Zing)
static func getCouponBonusChannel() -> Array:
	var channels := ItemVipCoupon.getInstance().getInstantBonusChannels()
	if channels.size() > 0:
		return channels
	return [CHANNEL_IAP_GOOGLE, CHANNEL_IAP_APPLE, CHANNEL_ZING]
