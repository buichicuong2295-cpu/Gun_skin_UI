## FbsEnum — GENERATED from client_master tools/protocol @ 34c8a2d5 (flatbuffers .fbs enums). Do not edit.
## Usage: ica.protocol.common.ErrorCode.Success -> FbsEnum.common.ErrorCode.Success
## Regenerate: node tools/pipeline/gen_fbs_schema.js
class_name FbsEnum
extends RefCounted


class command:
	enum Command {
		EVENT_24_INFO = 4041,
		EVENT_24_CLAIM_QUEST = 4042,
		EVENT_24_CLAIM_MS = 4043,
		EVENT_24_UPDATE = 4044,
		EVENT_24_NOTIFY_PASS_ACTIVE = 4045,
		SUPER_SPIN_INFO = 4081,
		SUPER_SPIN_SPIN = 4082,
		PICK_LUCK_INFO = 4101,
		PICK_LUCK_PICK = 4102,
	}


class common:
	enum ErrorCode {
		Success = 1,
		Fail = 2,
		NotFinish = 3,
		Already = 4,
		NotExist = 5,
		Invalid = 6,
	}


class event23:
	enum Status {
		Block = 0,
		Pass = 1,
		Done = 2,
	}
	enum ClaimType {
		Quest = 0,
		Milestone = 1,
		All = 2,
	}


class event24:
	enum Status {
		Progress = 0,
		Pass = 1,
		Done = 2,
	}
	enum MilestoneType {
		Free = 0,
		Pass = 1,
	}


class event25:
	enum MSStatus {
		Locked = 0,
		Unlocked = 1,
		Claimed = 2,
	}
	enum MSRewardType {
		Free = 0,
		Paid = 1,
	}


class guild:
	enum GuildLeagueRewardMilestoneStatus {
		NONE = 0,
		BLOCK = 1,
		CLAIMED = 2,
		CAN_CLAIM = 3,
	}


class prophecy:
	enum BuffType {
		BUFF_NONE = 0,
		BUFF_FISH_PRIZE = 1,
		BUFF_TIME_ACTIVE = 2,
		BUFF_ITEM_COST = 3,
		BUFF_GUILD_SCORE = 4,
		BUFF_EXP = 5,
	}


class survey:
	enum SurveyID {
		None = 0,
		OnlySMS = 1,
		Offline = 10,
		MapSagaTA1 = 21,
		MapSagaTA2 = 22,
	}
