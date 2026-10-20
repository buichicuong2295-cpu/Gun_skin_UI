## NewsObject — ported from src/game/mail/data/NewsObject.js (hot news / changelog entry from NEWS_INFO)
class_name NewsObject
extends RefCounted

enum TYPE { BANNER, TEXT }

var id := 0
var startTime := 0
var title := ""
var description := ""
var externalLink := ""
var type := ""
var isChangelog := false


func getId() -> int: return id
func getStartTime() -> int: return startTime
func getTitle() -> String: return title
func getDescription() -> String: return description
func getExternalLink() -> String: return externalLink


func getCachedKey() -> String:
	if isChangelog:
		return externalLink  # external link is the changelog's cached key
	return "news_" + str(id) + str(startTime)


func hasRead() -> bool:
	return UserData.getBoolFromKey(getCachedKey(), false)


func read() -> void:
	UserData.setBoolFromKey(getCachedKey(), true)


## red dot of the inbox icon in the main menu
func getInboxCachedKey() -> String:
	return "inbox_" + getCachedKey()


func hasAware() -> bool:
	return UserData.getBoolFromKey(getInboxCachedKey(), false)


func aware() -> void:
	UserData.setBoolFromKey(getInboxCachedKey(), true)


func hasRedDot() -> bool:
	return not hasRead()


func getType() -> int:
	return TYPE.BANNER if title == "<BANNER/>" else TYPE.TEXT
