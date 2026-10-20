## GENERATED from client_master src/game/room/RoomConstants.js. Do not edit.
## Regenerate: node tools/pipeline/gen_room_constants.js
class_name RoomConstants
extends RefCounted

## RoomConstants.ROOM_TYPE
const ROOM_TYPE := {"NONE":0,"NORMAL":1,"VIP_GOLD":2,"VIP_PLATINUM":3,"AQUARIUM":4,"DRAGON_PALACE":5}
const FISH_NOT_ROTATE := [22, 27, 28]
const FISH_FLIP_X := [53, 54, 55, 59, 60, 61]
const ELEMENTAL_DRAGONS := [65, 66, 67, 68, 69]
const COUNTED_BOSSES := [20, 16, 15, 17, 18, 19, 21, 22, 23, 25, 26, 30, 24, 48, 31, 49, 63, 64, 65, 66, 67, 68, 69, 71, 72, 73, 90, 74]


## FishType
class FishType:
	const BACKGROUND := -2
	const NONE := -1
	const FISH_BOSS := 0
	const FISH_NEMO := 1
	const FISH_CAXANH := 2
	const FISH_CABACHTUOC := 3
	const FISH_CACHIM := 4
	const FISH_CADENLONG := 5
	const FISH_CAXANHDAI := 6
	const FISH_RUA := 7
	const FISH_STARFISH := 8
	const FISH_CAXANHTENLUA := 9
	const FISH_CADUOI := 10
	const FISH_TIENCADO := 11
	const FISH_TIENCAHONG := 12
	const FISH_TIENCAHOCSINH := 13
	const FISH_CADENPIN := 14
	const FISH_TIENCAVANG := 15
	const FISH_CATHANTAI := 16
	const FISH_COC := 17
	const FISH_GA := 18
	const FISH_FOX := 19
	const DRAGON := 20
	const JACKPOT := 21
	const MINI_JACKPOT := 22
	const THUNDER_CAT := 23
	const FESTIVAL_FISH := 24
	const LION := 25
	const PIRANHA := 26
	const SEA_HORSE := 27
	const HERMIT_CRAB := 28
	const JELLY_FISH := 29
	const WHEEL_BOSS := 30
	const ELECTRIC_EEL := 31
	const GUILD_LEAGUE_FISH := -999
	const GUPPY := 40
	const GOLDFISH := 41
	const KOI_FISH := 42
	const SWORDFISH := 43
	const SEA_DOG := 44
	const SAILOR_MERMAID := 45
	const SHARK_MERMAID := 46
	const BUSINESS_MERMAID := 47
	const OCTOPUS_MERMAID := 48
	const GOLDEN_CARP := 49
	const AXOLOTL := 51
	const OTTER := 52
	const RED_DRAGON := 53
	const BLUE_DRAGON := 54
	const BROWN_DRAGON := 55
	const GREEN_DRAGON := 56
	const IRON_DRAGON := 57
	const FAIRY_DRAGON := 58
	const THUNDER_DRAGON := 59
	const DARK_DRAGON := 60
	const LIGHT_DRAGON := 61
	const WHALE := 62
	const DRAGON_MERMAID := 63
	const KING_DRAGON := 64
	const METAL_DRAGON := 65
	const WOOD_DRAGON := 66
	const WATER_DRAGON := 67
	const FIRE_DRAGON := 68
	const EARTH_DRAGON := 69
	const JACKPOT_DRAGON := 1000
	const JACKPOT_LION := 1001
	const JACKPOT_TURTLE := 1002
	const FIVE_ELEMENTS_DRAGON := 70
	const PEGASUS_WHITE := 71
	const PEGASUS_SKY := 72
	const PEGASUS_DIVINE := 73
	const HORSE_GREEN := 81
	const HORSE_BROWN := 82
	const HORSE_PURPLE := 83
	const HORSE_EARTH := 84
	const HORSE_FIRE := 85
	const HORSE_MOUNTAIN := 86
	const UNICORN_BUTTERFLY := 87
	const UNICORN_FAIRY := 88
	const UNICORN_DRAGON := 89
	const MERMAID_UNICORN := 90
	const MEGALOT := 74


## BUFF_ID
class BuffId:
	const PHOENIX := 1
	const FOX := 2
	const FREEZE := 16
	const AUTO_IAM := 32
	const SPEED_UP := 64
	const X2EXP := 128
	const ANTI_BOMB := 4096
	const DEFROST := 8192
	const BUFF_GOLD := 4
	const THUNDER_CAT_SKILL := 16384
	const SUMMON_BOSS := 32768
	const LION_AOE := 65536
	const PIRANHA := 131072
	const ELECTRIC_EEL := 262144
	const PEGASUS := 524288


## GunModeId
class GunModeId:
	const NORMAL := 0
	const x100 := 1
	const x10K := 2
