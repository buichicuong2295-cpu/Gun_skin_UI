## ChannelMission — ported from src/game/channelMission/data/channelMission.js
## One channel mission (read a payment guide, the quiz, link / pay by a channel): its count, claims and stars.
class_name ChannelMission
extends RefCounted

const STATUS := ChannelMissionConstants.STATUS

var id := -111
var status := -111
var icon := "mission_icon_zl.png"
var description := ""
var valueSort := 0
var numStar := 0
var count := 0
var numClaimed := 0
var numLimitClaim := 0


func getId() -> int: return id
func getStatus() -> int: return status
func getIcon() -> String: return icon
func isFinished() -> bool: return status == STATUS.FINISHED
func isClaimed() -> bool: return status == STATUS.CLAIMED


func claim() -> void:
	numClaimed += 1
	updateStatus()


func setId(v: int) -> void:
	id = v
	icon = ChannelMissionConstants.getIcon(v)
	valueSort += v


func setCount(v: int) -> void: count = v


func doCount() -> void:
	count += 1
	updateStatus()


func setNumClaimed(v: int) -> void: numClaimed = v
func setNumStar(v: int) -> void: numStar = v
func setLimitClaim(v: int) -> void: numLimitClaim = v


func updateStatus() -> void:
	status = STATUS.PROCESSING
	if numClaimed >= numLimitClaim:
		status = STATUS.CLAIMED
	elif count > numClaimed:
		status = STATUS.FINISHED
	if isFinished():
		valueSort = 100
	if isClaimed():
		valueSort = 0


func setDescription(v: String) -> void: description = v
func getDescription() -> String: return description
func getValueSort() -> int: return valueSort
func getNumStar() -> int: return numStar
