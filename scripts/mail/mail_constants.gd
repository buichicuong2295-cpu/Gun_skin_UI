## MailConstants — ported from src/game/mail/MailConstants.js (MAIL_CONSTANTS + MailboxReturnCode)
class_name MailConstants
extends RefCounted

const TYPE := {
	"NONE": 0,
	"GIFT": 1,
	"MESSAGE": 2,
	"BROWSER": 3,
	"WEBVIEW": 4,
	"AUTHORIZE": 5,
}

## MailboxReturnCode
const RETURN_CODE := {
	"SUCCESS": 1,
	"OUT_OF_DATE": 3,
}

## MailModule.refreshRedDotMenu -> LobbyScene.refreshReddotInbox: the lobby listens to this instead of being called
const EVENT_REFRESH_RED_DOT := "MAIL_REFRESH_RED_DOT"

## rewards never shown / flown when a mail is claimed
const IGNORE_REWARD_IDS := [ItemConstants.ITEM_ID.EVENT16_FRUIT_BASKET]
