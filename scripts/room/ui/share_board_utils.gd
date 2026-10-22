## ShareBoardUtils — ported from src/game/room/ui/shareBoardUtils.js: which reward board a catch shows and how.
## (Dragon5Board's _layoutLightOn / _layoutLightOff are unused in the JS.) TODO(GĐ4): snake boards of the India market.
class_name ShareBoardUtils
extends RefCounted

const FT := RoomConstants.FishType


## shareBoardUtils.createBoard(fishType, boardType) -> JS board class name ("" = no board)
static func getBoardClass(fishType: int, boardType: int = -1) -> String:
	match fishType:
		FT.DRAGON:
			# getDragonSuperBoard / BigBoard / SmallBoard (the snake boards in the India market)
			match boardType:
				RoomModule.BOARD_TYPE.DRAGON_SUPER: return "SuperDragonBoard"
				RoomModule.BOARD_TYPE.DRAGON_BIG: return "BigDragonBoard"
				RoomModule.BOARD_TYPE.DRAGON_ANGEL: return "AngelDragonBoard"
				RoomModule.BOARD_TYPE.DRAGON_DEMON: return "DemonDragonBoard"
				RoomModule.BOARD_TYPE.DRAGON_MECHA: return "MechaDragonBoard"
			return "SmallDragonBoard"
		FT.JACKPOT:
			# JackpotBoard.create(boardType || skin, channel): boardType overrides the skin (tests only, 9d35b63e5b)
			match boardType if boardType > 0 else JackpotInfo.getInstance().getSkin():
				JackpotInfo.SKIN.CRAB: return "CrabJackpotBoard"
				JackpotInfo.SKIN.DRAGON: return "DragonJackpotBoard"
				JackpotInfo.SKIN.LION: return "LionJackpotBoard"
				JackpotInfo.SKIN.TURTLE: return "TurtleJackpotBoard"
			return "JackpotBoard"
		FT.FISH_TIENCAVANG: return "MermaidBoard"
		FT.FISH_CATHANTAI: return "WhealthFishBoard"
		FT.WHEEL_BOSS: return "WheelBossBoard"
		FT.FISH_COC: return "FrogBoard"
		FT.MINI_JACKPOT: return "CrocBoard"
		FT.THUNDER_CAT: return "ThunderCatBoard"
		FT.LION: return "LionBoard"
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
## fishSkinId: MermaidBoard.setFishSkinId (the golden mermaid skins 4 .. 6 have their own board: "MermaidBoard@<skin>")
static func showShareBoard(room: RoomScene, user: GuiUserInRoom, fishType: int, reward: float, boardType: int = -1, hordeId: int = -1,
		fishSkinId: int = 0) -> ShareBoard:
	if room == null or user == null or user.userInfo == null:
		return null
	var board: ShareBoard
	var cls := getBoardClass(fishType, boardType)
	if fishSkinId > 0 and ShareBoard.hasBoard("%s@%d" % [cls, fishSkinId]):
		cls = "%s@%d" % [cls, fishSkinId]
	if DragonGachaLayer.isDragonGacha(fishType):
		board = ShareBoard.createDragon5(boardType)  # game.Dragon5Board.create(fishType, boardType)
	else:
		board = ShareBoard.create(cls)
	if board == null:
		return null
	var isMe := user.isMe()
	var lifeTime := 5.0 if fishType == FT.DRAGON and isMe else 3.0
	if board.boardClass == "Dragon5Board":
		lifeTime = board.getLifeTime()
	board.setIsMe(isMe)
	board.setHordeId(hordeId)
	board.setUserId(user.userInfo["userId"])
	board.setUserName(LobbyLayer.getDisplayName(user.userInfo))
	board.setMemberShipLevel(int(user.userInfo.get("memberShipLevel", 0)))
	board.setAvatar(str(user.userInfo.get("avatar", "")))
	board.setReward(reward)
	board.z_index = RoomScene.Z_MY_BOARD if isMe else RoomScene.Z_FISH_BOARD  # zOrderMyBoard / zOrderFishBoard
	room.add_child(board)
	board.show_board(lifeTime, room.toGlobal(user.pointFrom))
	return board


## showShareBoardOther(room, userId, userName, fishType, reward, boardType, hordeId): a winner from another room —
## their name / avatar (AvatarModule), not mine, and the board flies off the top of the screen
static func showShareBoardOther(room: RoomScene, userId: int, userName: String, fishType: int, reward: float, boardType: int = -1,
		hordeId: int = -1) -> ShareBoard:
	if room == null:
		return null
	var board := ShareBoard.create(getBoardClass(fishType, boardType))
	if board == null:
		return null
	board.setIsMe(false)
	board.setHordeId(hordeId)
	board.setUserId(userId)
	# only for a player of another table (the Megalot jelly winner): no rank known here -> the plain name
	board.setUserName(userName if userName != "" else str(userId))
	board.setAvatar(AvatarModule.getInstance().checkAndSendAvatarReq(userId))
	board.setReward(reward)
	board.z_index = RoomScene.Z_FISH_BOARD
	room.add_child(board)
	var top := RoomUtil.convertPosForMyView(Vector2(RoomUtil.WIN_SIZE.x * 0.5, RoomUtil.WIN_SIZE.y * 1.1), room.myRotation)
	board.show_board(3.0, room.toGlobal(top))
	return board
