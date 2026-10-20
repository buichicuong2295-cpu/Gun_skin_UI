## Connect to configured server (default local) and handshake; login only if config_env.json has UserId.
## Run: godot --headless --path . res://tests/poc/net_handshake.tscn
extends Node

var _login: LoginNetworkManager

func _ready() -> void:
	var net = Net
	_login = LoginNetworkManager.getInstance()
	net.addHandler(_login)
	_login.addDelegate(self)
	print("server=", GC.SERVER_ID, " addr=", net.serverInfo.getAddress(), " userId=", GC.LOGIN_USER_ID)
	if GC.LOGIN_USER_ID > 0:
		_login.loginWithID(GC.LOGIN_USER_ID)
	else:
		net.serverInfo.reloadData(func(): net.connectServer(_on_connected))
	await get_tree().create_timer(15.0).timeout
	print("TIMEOUT")
	get_tree().quit(1)

func _on_connected(ok: bool) -> void:
	print("connected=", ok)
	if ok:
		_login.sendHandshakeRequest(func(): print("HANDSHAKE TIMEOUT"); get_tree().quit(1))

func onHandshakeResponse(r: InPacket) -> void:
	print("HANDSHAKE OK error=", r.getError())
	if GC.LOGIN_USER_ID <= 0:
		get_tree().quit(0)

func onLoginResponse(r: InPacket) -> void:
	print("LOGIN OK error=", r.getError())
	await get_tree().create_timer(3.0).timeout  # let post-login packets arrive
	get_tree().quit(0)

func onLoginFailed(msg: String) -> void:
	print("LOGIN FAILED ", msg)
	get_tree().quit(1)
