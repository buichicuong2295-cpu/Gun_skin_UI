## CCParticleSystem — cc.ParticleSystem (CCParticleSystem.js) running the Cocos particle plists as they are:
## same emitter maths (gravity / radius modes, variances, emit counter), square quads of `size` px, colours
## interpolated per particle. Simulation runs in Cocos space (y up, rotation clockwise), drawn y-down.
## Export: *.plist must be in the export include filter (they are copied raw, not imported).
class_name CCParticleSystem
extends Node2D

enum { MODE_GRAVITY = 0, MODE_RADIUS = 1 }
enum { TYPE_FREE = 0, TYPE_RELATIVE = 1, TYPE_GROUPED = 2 }
const DURATION_INFINITY := -1.0
const START_SIZE_EQUAL_TO_END_SIZE := -1.0
const START_RADIUS_EQUAL_TO_END_RADIUS := -1.0

static var _dictCache: Dictionary = {}  # plist path -> parsed dictionary
static var _texCache: Dictionary = {}  # plist path -> Texture2D

var plistFile := ""
var autoRemoveOnFinish := false
var positionType := TYPE_FREE
var emitterMode := MODE_GRAVITY
var duration := 0.0
var life := 0.0
var lifeVar := 0.0
var angle := 0.0
var angleVar := 0.0
var startSize := 0.0
var startSizeVar := 0.0
var endSize := 0.0
var endSizeVar := 0.0
var startSpin := 0.0
var startSpinVar := 0.0
var endSpin := 0.0
var endSpinVar := 0.0
var startColor := Color()  # 0..255 per channel, like cc.color
var startColorVar := Color()
var endColor := Color()
var endColorVar := Color()
var sourcePosition := Vector2.ZERO
var posVar := Vector2.ZERO
var emissionRate := 0.0
var totalParticles := 0
# mode A
var gravity := Vector2.ZERO
var speed := 0.0
var speedVar := 0.0
var radialAccel := 0.0
var radialAccelVar := 0.0
var tangentialAccel := 0.0
var tangentialAccelVar := 0.0
var rotationIsDir := false
# mode B
var startRadius := 0.0
var startRadiusVar := 0.0
var endRadius := 0.0
var endRadiusVar := 0.0
var rotatePerSecond := 0.0
var rotatePerSecondVar := 0.0

var texture: Texture2D = null
var blendSrc := 1
var blendDst := 771

var particleCount := 0
var _isActive := true
var _elapsed := 0.0
var _emitCounter := 0.0
var _particles: Array[Dictionary] = []


## cc.ParticleSystem.create(plistFile); position comes from sourcePositionx/y like initWithDictionary
static func create(file: String) -> CCParticleSystem:
	var p := CCParticleSystem.new()
	p.initWithFile(file)
	return p


func initWithFile(file: String) -> bool:
	plistFile = file
	var dict := _loadDict(file)
	if dict.is_empty():
		push_warning("CCParticleSystem: cannot read %s" % file)
		return false
	return initWithDictionary(dict)


func initWithDictionary(d: Dictionary) -> bool:
	_initWithTotalParticles(int(_f(d, "maxParticles")))
	angle = _f(d, "angle")
	angleVar = _f(d, "angleVariance")
	duration = _f(d, "duration")
	blendSrc = int(_f(d, "blendFuncSource"))
	blendDst = int(_f(d, "blendFuncDestination"))
	startColor = _color(d, "startColor")
	startColorVar = _color(d, "startColorVariance")
	endColor = _color(d, "finishColor")
	endColorVar = _color(d, "finishColorVariance")
	startSize = _f(d, "startParticleSize")
	startSizeVar = _f(d, "startParticleSizeVariance")
	endSize = _f(d, "finishParticleSize")
	endSizeVar = _f(d, "finishParticleSizeVariance")
	setCocosPosition(Vector2(_f(d, "sourcePositionx"), _f(d, "sourcePositiony")))
	posVar = Vector2(_f(d, "sourcePositionVariancex"), _f(d, "sourcePositionVariancey"))
	startSpin = _f(d, "rotationStart")
	startSpinVar = _f(d, "rotationStartVariance")
	endSpin = _f(d, "rotationEnd")
	endSpinVar = _f(d, "rotationEndVariance")
	emitterMode = int(_f(d, "emitterType"))
	if emitterMode == MODE_GRAVITY:
		gravity = Vector2(_f(d, "gravityx"), _f(d, "gravityy"))
		speed = _f(d, "speed")
		speedVar = _f(d, "speedVariance")
		radialAccel = _f(d, "radialAcceleration")
		radialAccelVar = _f(d, "radialAccelVariance")
		tangentialAccel = _f(d, "tangentialAcceleration")
		tangentialAccelVar = _f(d, "tangentialAccelVariance")
		var rd = d.get("rotationIsDir")
		rotationIsDir = rd != null and (str(rd).to_lower() == "true" or str(rd) == "1")
	elif emitterMode == MODE_RADIUS:
		startRadius = _f(d, "maxRadius")
		startRadiusVar = _f(d, "maxRadiusVariance")
		endRadius = _f(d, "minRadius")
		endRadiusVar = 0.0
		rotatePerSecond = _f(d, "rotatePerSecond")
		rotatePerSecondVar = _f(d, "rotatePerSecondVariance")
	else:
		push_warning("CCParticleSystem: invalid emitterType in %s" % plistFile)
		return false
	life = _f(d, "particleLifespan")
	lifeVar = _f(d, "particleLifespanVariance")
	# Cocos divides by a 0 lifespan too: an infinite rate emits every particle at once (fire.plist big-reward burst)
	emissionRate = totalParticles / life if life != 0 else INF
	setTexture(_loadTexture(plistFile, d))
	_updateBlend()
	return true


func _initWithTotalParticles(n: int) -> void:
	totalParticles = n
	_particles.clear()
	for i in n:
		_particles.append({})
	_isActive = true
	positionType = TYPE_FREE
	emitterMode = MODE_GRAVITY
	autoRemoveOnFinish = false


func setTexture(tex: Texture2D) -> void:
	texture = tex
	queue_redraw()


func setAutoRemoveOnFinish(v: bool) -> void:
	autoRemoveOnFinish = v


func setPositionType(t: int) -> void:
	positionType = t


func setCocosPosition(p: Vector2) -> void:
	position = Vector2(p.x, -p.y)


func setTotalParticles(n: int) -> void:
	totalParticles = n
	while _particles.size() < n:
		_particles.append({})


func isActive() -> bool:
	return _isActive


func isFull() -> bool:
	return particleCount >= totalParticles


## stop emitting; living particles run until they die
func stopSystem() -> void:
	_isActive = false
	_elapsed = duration
	_emitCounter = 0.0


## kill every living particle and emit again
func resetSystem() -> void:
	_isActive = true
	_elapsed = 0.0
	for i in particleCount:
		_particles[i]["timeToLive"] = 0.0


func addParticle() -> bool:
	if isFull():
		return false
	_initParticle(_particles[particleCount])
	particleCount += 1
	return true


static func _rnd() -> float:
	return randf() * 2.0 - 1.0  # cc.randomMinus1To1


func _initParticle(p: Dictionary) -> void:
	var ttl := maxf(0.0, life + lifeVar * _rnd())
	p["timeToLive"] = ttl
	p["pos"] = sourcePosition + Vector2(posVar.x * _rnd(), posVar.y * _rnd())
	var s := Color(clampf(startColor.r + startColorVar.r * _rnd(), 0, 255), clampf(startColor.g + startColorVar.g * _rnd(), 0, 255),
		clampf(startColor.b + startColorVar.b * _rnd(), 0, 255), clampf(startColor.a + startColorVar.a * _rnd(), 0, 255))
	var e := Color(clampf(endColor.r + endColorVar.r * _rnd(), 0, 255), clampf(endColor.g + endColorVar.g * _rnd(), 0, 255),
		clampf(endColor.b + endColorVar.b * _rnd(), 0, 255), clampf(endColor.a + endColorVar.a * _rnd(), 0, 255))
	p["color"] = s
	p["deltaColor"] = Color((e.r - s.r) / ttl, (e.g - s.g) / ttl, (e.b - s.b) / ttl, (e.a - s.a) / ttl) if ttl > 0 else Color(0, 0, 0, 0)
	var startS := maxf(0.0, startSize + startSizeVar * _rnd())
	p["size"] = startS
	if endSize == START_SIZE_EQUAL_TO_END_SIZE:
		p["deltaSize"] = 0.0
	else:
		var endS := maxf(0.0, endSize + endSizeVar * _rnd())
		p["deltaSize"] = (endS - startS) / ttl if ttl > 0 else 0.0
	var startA := startSpin + startSpinVar * _rnd()
	var endA := endSpin + endSpinVar * _rnd()
	p["rotation"] = startA
	p["deltaRotation"] = (endA - startA) / ttl if ttl > 0 else 0.0
	p["startPos"] = _emitterPos()
	var a := deg_to_rad(angle + angleVar * _rnd())
	if emitterMode == MODE_GRAVITY:
		var sp := speed + speedVar * _rnd()
		p["dir"] = Vector2(cos(a), sin(a)) * sp
		p["radialAccel"] = radialAccel + radialAccelVar * _rnd()
		p["tangentialAccel"] = tangentialAccel + tangentialAccelVar * _rnd()
		if rotationIsDir:
			p["rotation"] = -rad_to_deg((p["dir"] as Vector2).angle())
	else:
		var sr := startRadius + startRadiusVar * _rnd()
		var er := endRadius + endRadiusVar * _rnd()
		p["radius"] = sr
		p["deltaRadius"] = 0.0 if endRadius == START_RADIUS_EQUAL_TO_END_RADIUS or ttl <= 0 else (er - sr) / ttl
		p["angle"] = a
		p["degreesPerSecond"] = deg_to_rad(rotatePerSecond + rotatePerSecondVar * _rnd())


## convertToWorldSpace(0,0) for TYPE_FREE, the node position for TYPE_RELATIVE (both in Cocos y-up)
func _emitterPos() -> Vector2:
	if positionType == TYPE_FREE:
		var g := get_global_transform().origin if is_inside_tree() else position
		return Vector2(g.x, -g.y)
	if positionType == TYPE_RELATIVE:
		return Vector2(position.x, -position.y)
	return Vector2.ZERO


func _process(dt: float) -> void:
	if _isActive and emissionRate > 0:
		var rate := 1.0 / emissionRate
		if particleCount < totalParticles:
			_emitCounter += dt
		while particleCount < totalParticles and _emitCounter > rate:
			addParticle()
			_emitCounter -= rate
		_elapsed += dt
		if duration != DURATION_INFINITY and duration < _elapsed:
			stopSystem()
	var current := _emitterPos()
	if visible:
		var i := 0
		while i < particleCount:
			var p: Dictionary = _particles[i]
			p["timeToLive"] -= dt
			if p["timeToLive"] > 0:
				if emitterMode == MODE_GRAVITY:
					var pos: Vector2 = p["pos"]
					var radial := pos.normalized() if pos != Vector2.ZERO else Vector2.ZERO
					var tangential: Vector2 = Vector2(-radial.y, radial.x) * p["tangentialAccel"]
					radial *= p["radialAccel"]
					p["dir"] += (radial + tangential + gravity) * dt
					p["pos"] = pos + p["dir"] * dt
				else:
					p["angle"] += p["degreesPerSecond"] * dt
					p["radius"] += p["deltaRadius"] * dt
					p["pos"] = Vector2(-cos(p["angle"]) * p["radius"], -sin(p["angle"]) * p["radius"])
				var c: Color = p["color"]
				var dc: Color = p["deltaColor"]
				p["color"] = Color(c.r + dc.r * dt, c.g + dc.g * dt, c.b + dc.b * dt, c.a + dc.a * dt)
				p["size"] = maxf(0.0, p["size"] + p["deltaSize"] * dt)
				p["rotation"] += p["deltaRotation"] * dt
				var newPos: Vector2 = p["pos"]
				if positionType == TYPE_FREE or positionType == TYPE_RELATIVE:
					newPos -= current - p["startPos"]
				p["drawPos"] = newPos
				i += 1
			else:
				if i != particleCount - 1:
					_particles[i] = _particles[particleCount - 1]
					_particles[particleCount - 1] = p
				particleCount -= 1
				if particleCount == 0 and autoRemoveOnFinish:
					queue_free()
					return
	queue_redraw()


func _draw() -> void:
	if texture == null:
		return
	var tsize := texture.get_size()
	for i in particleCount:
		var p: Dictionary = _particles[i]
		if not p.has("drawPos"):
			continue
		var c: Color = p["color"]
		var mod := Color(clampf(c.r, 0, 255) / 255.0, clampf(c.g, 0, 255) / 255.0, clampf(c.b, 0, 255) / 255.0, clampf(c.a, 0, 255) / 255.0)
		var s: float = p["size"]
		var dp: Vector2 = p["drawPos"]
		draw_set_transform(Vector2(dp.x, -dp.y), deg_to_rad(p["rotation"]), Vector2(s / tsize.x, s / tsize.y))
		draw_texture(texture, -tsize * 0.5, mod)
	draw_set_transform(Vector2.ZERO)


## (x, ONE) -> additive; anything else -> normal mix (native Cocos premultiplies PNGs, so ONE / ONE_MINUS_SRC_ALPHA is plain alpha)
func _updateBlend() -> void:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD if blendDst == 1 else CanvasItemMaterial.BLEND_MODE_MIX
	material = m


static func _f(d: Dictionary, key: String) -> float:
	var v = d.get(key)
	if v == null or (v is String and v == ""):
		return 0.0
	return float(v)


static func _color(d: Dictionary, prefix: String) -> Color:
	return Color(_f(d, prefix + "Red") * 255, _f(d, prefix + "Green") * 255, _f(d, prefix + "Blue") * 255, _f(d, prefix + "Alpha") * 255)


static func _loadDict(file: String) -> Dictionary:
	if _dictCache.has(file):
		return _dictCache[file]
	var d := PlistReader.readFile(file)
	_dictCache[file] = d
	return d


## textureFileName next to the plist (imported png), else the embedded gzip+base64 textureImageData
static func _loadTexture(file: String, d: Dictionary) -> Texture2D:
	if _texCache.has(file):
		return _texCache[file]
	var tex: Texture2D = null
	var name := str(d.get("textureFileName", ""))
	if name != "":
		var path := file.get_base_dir().path_join(name)
		if ResourceLoader.exists(path):
			tex = load(path)
	if tex == null:
		var data := str(d.get("textureImageData", ""))
		if data != "":
			var raw := Marshalls.base64_to_raw(data)
			if raw.size() > 2 and raw[0] == 0x1f and raw[1] == 0x8b:
				raw = raw.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
			var img := Image.new()
			if img.load_png_from_buffer(raw) == OK:
				tex = ImageTexture.create_from_image(img)
			else:
				push_warning("CCParticleSystem: embedded texture of %s is not a png" % file)
	_texCache[file] = tex
	return tex


## cc.ParticleSun (CCParticleExamples): 350 particles, endless, speed 20 +- 5 all around, life 1 +- 0.5, size 30 +- 10,
## orange (194, 64, 31) to black, additive, fire.png
static func createSun(numberOfParticles: int = 350) -> CCParticleSystem:
	var p := CCParticleSystem.new()
	p._initWithTotalParticles(numberOfParticles)
	p.duration = DURATION_INFINITY
	p.emitterMode = MODE_GRAVITY
	p.gravity = Vector2.ZERO
	p.radialAccel = 0
	p.radialAccelVar = 0
	p.speed = 20
	p.speedVar = 5
	p.angle = 90
	p.angleVar = 360
	p.posVar = Vector2.ZERO
	p.life = 1
	p.lifeVar = 0.5
	p.startSize = 30
	p.startSizeVar = 10
	p.endSize = START_SIZE_EQUAL_TO_END_SIZE
	p.emissionRate = numberOfParticles / p.life
	p.startColor = Color(194, 64, 31, 255)
	p.startColorVar = Color(0, 0, 0, 0)
	p.endColor = Color(0, 0, 0, 255)
	p.endColorVar = Color(0, 0, 0, 0)
	p.blendSrc = 770
	p.blendDst = 1  # additive
	p._updateBlend()
	p.setTexture(load(Res.bullet_trail_fire_png))
	return p
