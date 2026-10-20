## BingoConstant — ported from src/game/mini-game/menu/bingo/BingoConstant.js
## Bingo ("Lẩu" / hotpot, MINIGAME5): 8 seats, a ticket of 3 numbers out of 1..50 shown on 5 dish slots.
class_name BingoConstant
extends RefCounted

const MAX_PLAYERS := 8
const AMOUNT_DICE_OF_TICKET := 3
const POOL_NUMBER := 5
const MIN_NUMBER := 1
const MAX_NUMBER := 50
const MAX_CHAT_HISTORY := 5
const MODE := 1

const AMOUNT_COLOR := 9
## box / big_box frames; "status" (taken) lives in BingoUtils._colorTaken
const COLORS := [
	{box = "Blue_Box.png", big_box = "Blue_Box_Big.png"},
	{box = "Brown_Box.png", big_box = "Brown_Box_Big.png"},
	{box = "Green_Box.png", big_box = "Green_Box_Big.png"},
	{box = "Orange_Box.png", big_box = "Orange_Box_Big.png"},
	{box = "Pink_Box.png", big_box = "Pink_Box_Big.png"},
	{box = "Purple_Box.png", big_box = "Purple_Box_Big.png"},
	{box = "Red_Box.png", big_box = "Red_Box_Big.png"},
	{box = "Yellow_Box.png", big_box = "Yellow_Box_Big.png"},
	{box = "Red_Box.png", big_box = "Red_Box_Big.png"},
]

const ACTION_POS := [
	Vector2(0.0000, -61.7410), Vector2(0.0000, -64.1410), Vector2(0.0000, -66.5410), Vector2(0.0001, -68.9410),
	Vector2(0.0001, -71.3410), Vector2(0.0001, -73.7410), Vector2(0.0001, -64.1410), Vector2(0.0001, -54.5410),
	Vector2(0.0001, -35.3411), Vector2(0.0001, -25.7411), Vector2(0.0001, -29.3411), Vector2(0.0001, -32.9411),
	Vector2(0.0001, -36.5411), Vector2(0.0001, -40.1411), Vector2(0.0000, -43.7411), Vector2(0.0000, -47.3410),
	Vector2(0.0000, -50.9410), Vector2(0.0000, -54.5410), Vector2(0.0000, -58.1410), Vector2(0.0000, -61.7410),
	Vector2(0.0000, -61.7410), Vector2(0.0000, -61.7410), Vector2(0.0000, -61.7410),
]

const ACTION_SCALE := [
	Vector2(1.0000, 1.0000), Vector2(1.0200, 0.9800), Vector2(1.0400, 0.9600), Vector2(1.0600, 0.9400),
	Vector2(1.0800, 0.9200), Vector2(1.1200, 0.8800), Vector2(1.1400, 0.8600), Vector2(1.1800, 0.8200),
	Vector2(1.2000, 0.8000), Vector2(1.1600, 0.8400), Vector2(1.1200, 0.8800), Vector2(1.0800, 0.9200),
	Vector2(1.0400, 0.9600), Vector2(1.0000, 1.0000), Vector2(0.9600, 1.0400), Vector2(0.9200, 1.0800),
	Vector2(0.8800, 1.1200), Vector2(0.8400, 1.1600), Vector2(0.8000, 1.2000), Vector2(0.9000, 1.1000),
	Vector2(1.0000, 1.0000), Vector2(1.1000, 0.9000), Vector2(1.0500, 0.9500), Vector2(1.0000, 1.0000),
]

const ACTION_ALPHA := [
	127, 127, 127, 127, 127, 127, 127, 127, 137, 158, 168, 178, 189, 200, 211, 222, 233, 244, 255, 255, 255, 255,
]
