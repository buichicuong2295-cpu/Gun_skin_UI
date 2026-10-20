## MailData — ported from src/game/mail/data/MailData.js (inbox items, hot news, changelog)
class_name MailData
extends RefCounted

static var _instance: MailData = null

var _listItems: Array = []  # MailObject
var _listHotNews: Array = []  # NewsObject
var _listChangelog: Array = []  # NewsObject


static func getInstance() -> MailData:
	if _instance == null:
		_instance = MailData.new()
	return _instance


func reset() -> void:
	_listItems = []
	_listHotNews = []
	_listChangelog = []


func getListItems() -> Array:
	return _listItems


func getItem(id: int) -> MailObject:
	for item in _listItems:
		if item.getID() == id:
			return item
	return null


func getIndexOfItem(id: int) -> int:
	for i in _listItems.size():
		if _listItems[i].getID() == id:
			return i
	return -111


func getListHotNews() -> Array:
	return _listHotNews


func setListItems(mails: Array) -> void:
	_listItems = mails


func setListHotNews(news: Array) -> void:
	news.sort_custom(func(a, b): return a.getStartTime() < b.getStartTime())
	_listHotNews = news


func addItem(mail: MailObject) -> void:
	var index := getIndexOfItem(mail.getID())
	if index >= 0:
		_listItems[index] = mail
	else:
		_listItems.append(mail)


func appendListItems(mails: Array) -> void:
	for item in mails:
		addItem(item)


func clearListItems() -> void:
	_listItems = []


func clearListHotNews() -> void:
	_listHotNews = []


func getListChangelog() -> Array:
	return _listChangelog


func setListChangelog(changelog: Array) -> void:
	changelog.sort_custom(func(a, b): return a.getStartTime() > b.getStartTime())
	_listChangelog = changelog


func clearListChangelog() -> void:
	_listChangelog = []


func hasChangelog() -> bool:
	return _listChangelog.size() > 0


func removeItem(id: int) -> bool:
	for i in _listItems.size():
		if _listItems[i].getID() == id:
			_listItems.remove_at(i)
			return true
	return false


func removeAllItem() -> void:
	_listItems = []


func removeItemByType(type: int) -> void:
	for i in _listItems.size():
		if _listItems[i].getMailType() == type:
			_listItems.remove_at(i)
			return


func hasItem(id: int) -> bool:
	return getIndexOfItem(id) >= 0


func hasReddot() -> bool:
	for item in _listHotNews:
		if not item.hasAware():
			return true
	if hasChangelogReddot():
		return true
	for item in _listItems:
		if item.hasRedDot():
			return true
	return false


func awareAllHotNews() -> void:
	for item in _listHotNews:
		item.aware()


func hasChangelogReddot() -> bool:
	for item in _listChangelog:
		if not item.hasAware():
			return true
	return false


func awareAllChangelog() -> void:
	for item in _listChangelog:
		item.aware()


## more than one mail with rewards -> "claim all" button
func hasItemToClaim() -> bool:
	var count := 0
	for item in _listItems:
		if item and item.hasReward():
			count += 1
	return count > 1
