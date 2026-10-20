## ShareBoardUtils — ported from src/game/room/ui/shareBoardUtils.js: which reward board a catch shows and how.
## TODO(GĐ2): dragon / snake boards by board type, jackpot skins, wheel boss, lion, thunder cat, pegasus,
##            megalot, Dragon5Board and FestivalFishBoard (their layouts are not captured yet).
class_name ShareBoardUtils
extends RefCounted

const FT := RoomConstants.FishType


## shareBoardUtils.createBoard(fishType, boardType) -> JS board class name ("" = no board)
static func getBoardClass(fishType: int, _boardType: int = -1) -> String:
	match fishType:
		FT.FISH_TIENCAVANG: return "MermaidBoard"
		FT.FISH_CATHANTAI: return "WhealthFishBoard"
		FT.WHEEL_BOSS: return "WheelBossBoard"
		FT.FISH_COC: return "FrogBoard"
		FT.DRAGON: return "SmallDragonBoard"
		FT.MINI_JACKPOT: return "CrocBoard"
		FT.THUNDER_CAT: return "ThunderCatBoard"
		FT.LION: return "LionBoard"
		FT.JACKPOT: return "JackpotBoard"
		FT.FESTIVAL_FISH: return "FestivalFishBoard"
		FT.OCTOPUS_MERMAID: return "OctopusMermaidBoard"
		FT.DRAGON_MERMAID: return "DragonMermaidBoard"
		FT.MERMAID_UNICORN: return "MermaidUnicornBoard"
		FT.GOLDEN_CARP: return "GoldenCarpBoard"
		FT.KING_DRAGON: return "KingDragonBoard"
		FT.PEGASUS_WHITE: return "PegasusBoard_1"
		FT.PEGASUS_SKY: return "PegasusBoard_2"
		FT.PEGASUS_DIVINE: return "PegasusBoard_3"
		FT.MEGALOT: return "MegalotBoard"
		ItemConstants.ITEM_ID.BOMB: return "BombBoard"
		ItemConstants.ITEM_ID.BOMB_5: return "SuperBombBoard"
	return ""


## shareBoardUtils.showBombBoard(user, boomID, reward, hordeId)
static func showBombBoard(user: GuiUserInRoom, boomID: int, reward: float, hordeId: int = -1) -> ShareBoard:
	var room := RoomScene.instance
	if room == null or not is_instance_valid(user):
		return null
	return showShareBoard(room, user, boomID, reward, -1, hordeId)


## showShareBoard(room, user, fishType, reward, boardType, hordeId): the board flies to the winner's cannon at the end
static func showShareBoard(room: RoomScene, user: GuiUserInRoom, fishType: int, reward: float, boardType: int = -1, hordeId: int = -1) -> ShareBoard:
	if room == null or user == null or user.userInfo == null:
		return null
	var board := ShareBoard.create(getBoardClass(fishType, boardType))
	if board == null:
		return null
	var isMe := user.isMe()
	var lifeTime := 5.0 if fishType == FT.DRAGON and isMe else 3.0
	board.setIsMe(isMe)
	board.setHordeId(hordeId)
	board.setUserId(user.userInfo["userId"])
	board.setUserName(LobbyLayer.getDisplayName(user.userInfo))
	board.setAvatar(str(user.userInfo.get("avatar", "")))
	board.setReward(reward)
	board.z_index = 4 if isMe else 3  # zOrderMyBoard / zOrderFishBoard: over the seats and labels
	room.add_child(board)
	board.show_board(lifeTime, room.toGlobal(user.pointFrom))
	return board
