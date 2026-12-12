extends Node3D

const Trial = preload("res://game/trial.gd")
const Forest = preload("res://game/forest.gd")
const Course = preload("res://game/course.gd")
const Run = preload("res://game/run.gd")
const Critter = preload("res://game/critter.gd")
const Yard = preload("res://game/yard.gd")
const EYE_HEIGHT = 1.58
const SLIDE_HEIGHT = 1.06
const START_PITCH = -0.15
var forest
var course = Course.new()
var camera = Camera3D.new()
var landing = MeshInstance3D.new()
var yard = Yard.new()

var net = preload("res://game/network.gd").new()
var ui = preload("res://game/interface.gd").new()
var sounds = preload("res://game/sounds.gd").new()
var actors = {}
var cat
var yaw = 0.0
var pitch = START_PITCH
var jumping = false
var online = false
var muted = false
var config = ConfigFile.new()
var new_best = false
var last_bag = 0
var last_stash = 0
var last_perks = [0, 0, 0]
var dizzy = false
var eye_height = EYE_HEIGHT
var time = 0.0


func _ready():
	config.load("user://records.cfg")
	muted = config.get_value("settings", "mute", false)
	AudioServer.set_bus_mute(0, muted)
	add_child(sounds)
	net.course = course
	net.lobby_changed.connect(lobby)
	net.disconnected.connect(failed)
	net.started.connect(start_run)
	net.finished.connect(finish)
	net.message.connect(ui.toast)
	add_child(net)
	add_child(yard)
	yard.setup(course)
	yard.hide()
	add_child(camera)
	var ring = TorusMesh.new()
	ring.inner_radius = 0.55
	ring.outer_radius = 0.68
	var light = StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.albedo_color = Color("55ffdc")
	ring.material = light
	landing.mesh = ring
	landing.hide()
	add_child(landing)
	var canvas = CanvasLayer.new()
	add_child(canvas)
	canvas.add_child(ui)
	ui.setup(self)
	menu_camera()


func menu_camera():
	landing.hide()
	camera.position = Vector3(-1.5, 13.1, -4.3)
	camera.look_at(Vector3(-0.32, 12.85, -9))
	camera.fov = 44


func record(kind, count):
	return config.get_value("best", kind + str(count), 0.0)


func toggle_audio():
	muted = not muted
	AudioServer.set_bus_mute(0, muted)
	config.set_value("settings", "mute", muted)
	config.save("user://records.cfg")


func race(level):
	net.stop()
	online = false
	net.names[1] = net.nickname
	clear_actors()
	yard.hide()
	if forest:
		forest.queue_free()
	var g = Trial.new(level)
	net.game = g
	g.previous_best = record(g.mode, 1)
	g.best_splits = config.get_value("splits", g.mode, [])
	var file = FileAccess.open("user://trail%d.ghost" % level, FileAccess.READ)
	if file and file.get_double() == g.previous_best:
		var path = file.get_var()
		if path is PackedVector3Array:
			g.ghost = path
	forest = Forest.new()
	add_child(forest)
	camera.environment = forest.setup(g)
	retry()


func retry():
	net.game.reset()
	new_best = false
	eye_height = EYE_HEIGHT
	ui.show_page("run")
	recenter()
	sounds.play("bank")
	forest.animate(0)


func recenter():
	jumping = false
	yaw = 0
	pitch = -0.29
	camera.fov = 76
	follow(0)


func race_step(g, cmd, dt):
	var falls = g.falls
	var checkpoint = g.checkpoint
	var count = g.collected.size()
	var ground = g.players[1].ground
	g.tick(cmd, dt)
	if g.falls != falls:
		recenter()
		sounds.play("ouch")
	elif g.outcome:
		new_best = not g.previous_best or g.time < g.previous_best
		if new_best:
			config.set_value("best", g.mode + "1", g.time)
			config.set_value("splits", g.mode, g.splits.duplicate())
			config.save("user://records.cfg")
			g.best_splits = g.splits.duplicate()
			g.previous_best = g.time
			g.ghost = g.samples.duplicate()
			var file = FileAccess.open("user://trail%d.ghost" % g.index, FileAccess.WRITE)
			if file:
				file.store_double(g.time)
				file.store_var(g.ghost)
		sounds.play("win")
		ui.show_page("end")
	elif ground and not g.players[1].ground and g.players[1].vel.y > 7:
		sounds.play("jump", -12)
	elif g.checkpoint != checkpoint:
		sounds.play("bank", -13)
	elif count != g.collected.size():
		sounds.play("perk" if not g.streak else "pickup", -12)
	elif not ground and g.players[1].ground:
		sounds.play("land", -8)


func solo(with_cat):
	net.stop()
	net.names[1] = net.nickname
	net.mode = "Cat chase" if with_cat else "Co-op"
	net.begin()


func clear_actors():
	for actor in actors.values():
		actor.queue_free()
	actors.clear()
	if is_instance_valid(cat):
		cat.queue_free()
	cat = null
	menu_camera()


func clear_forest():
	if forest:
		forest.queue_free()
		forest = null
	camera.environment = null


func home():
	clear_forest()
	yard.hide()
	net.stop()
	online = false
	clear_actors()
	ui.show_page("home")


func failed(reason):
	home()
	ui.toast(reason)


func return_lobby():
	net.game = null
	net.update_lobby()


func lobby():
	clear_forest()
	online = true
	clear_actors()
	ui.show_page("lobby")


func start_run():
	yard.show()
	clear_actors()
	var g = net.game
	for id in g.players:
		if id == multiplayer.get_unique_id():
			continue
		var squirrel = Critter.new()
		add_child(squirrel)
		var s = g.players[id]
		squirrel.setup(s.slot)
		squirrel.position = s.pos
		actors[id] = squirrel
		var tag = Label3D.new()
		tag.text = net.names[id]
		tag.name = "Nameplate"
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.font_size = 48
		tag.outline_size = 12
		tag.pixel_size = 0.008
		tag.position.y = 2.94
		squirrel.add_child(tag)
	if g.mode == "Cat chase":
		cat = Critter.new()
		add_child(cat)
		cat.setup(1, true)
		cat.position = g.cat
	last_bag = 0
	last_stash = 0
	last_perks = [0, 0, 0]
	dizzy = false
	jumping = false
	new_best = false
	eye_height = EYE_HEIGHT
	yaw = TAU * g.players[multiplayer.get_unique_id()].slot / g.players.size()
	pitch = START_PITCH
	camera.fov = 70
	ui.show_page("run")
	sounds.play("bank")
	follow(0)


func finish():
	var g = net.game
	var best = record(g.mode, g.starting_count)
	var eligible = (
		g.outcome == "Winter stash full!" and not g.hunter and g.players.size() == g.starting_count
	)
	if eligible and (not best or g.time < best):
		new_best = true
		config.set_value("best", g.mode + str(g.starting_count), g.time)
		config.save("user://records.cfg")
	sounds.play("win" if g.outcome in ["Winter stash full!", "Flying squirrel exposed!"] else "ouch")
	ui.show_page("end")


func _notification(what):
	if (
		what == NOTIFICATION_APPLICATION_FOCUS_OUT
		and is_instance_valid(ui)
		and ui.screen == "run"
		and net.names.size() == 1
	):
		jumping = false
		ui.show_page("pause")


func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F11:
			var win = get_window()
			win.mode = (
				Window.MODE_WINDOWED if win.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
			)
		if event.keycode == KEY_M:
			toggle_audio()
			if ui.screen in ["home", "pause"]:
				ui.show_page(ui.screen)
		if event.keycode == KEY_ESCAPE:
			match ui.screen:
				"run":
					ui.show_page("pause")
				"pause":
					ui.show_page("run")
				"controls":
					ui.show_page("pause")
				"guide", "trails", "solo", "online", "help", "connecting":
					home()
			return
	if ui.screen != "run" or not net.game:
		return
	if forest and event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_R:
				net.game.respawn(net.game.started)
				recenter()
			KEY_T:
				retry()
			KEY_SPACE:
				jumping = true
		return
	if event is InputEventMouseMotion:
		yaw -= event.relative.x * 0.003
		pitch = clampf(pitch - event.relative.y * 0.0026, -1.52, 1.52)
	elif (
		not forest
		and event is InputEventMouseButton
		and event.button_index == MOUSE_BUTTON_LEFT
		and event.pressed
	):
		net.act("pounce", yaw)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE:
				jumping = true
			KEY_Q:
				yaw += PI
			KEY_B:
				net.act("bell")
			KEY_E:
				net.act("throw", yaw)
			KEY_F:
				net.act("trap")
		var index = event.keycode - KEY_1
		var g = net.game
		if index >= 0 and index < 8:
			if g.vote_time > g.time:
				if index < g.players.size():
					net.act("vote", g.players.keys()[index])
			elif index < 3:
				var s = g.players[multiplayer.get_unique_id()]
				if s.perks[index] == 3:
					ui.toast("Perk at maximum")
				elif s.points < g.cost(s, index):
					ui.toast("Bank acorns to earn more perk points")
				else:
					net.act("upgrade", index)


func key(a, b):
	return int(Input.is_key_pressed(a) or Input.is_key_pressed(b))


func _physics_process(dt):
	var g = net.game
	if not g or g.outcome:
		return
	var cmd = Run.EMPTY.duplicate()
	if ui.screen == "run":
		var x = key(KEY_D, KEY_RIGHT) - key(KEY_A, KEY_LEFT)
		var z = key(KEY_S, KEY_DOWN) - key(KEY_W, KEY_UP)
		cmd.wish = Vector3(x, 0, z).normalized().rotated(Vector3.UP, yaw)
		cmd.slide = bool(key(KEY_CTRL, KEY_SHIFT))
		cmd.jump = jumping
		cmd.hold = Input.is_key_pressed(KEY_SPACE)
		if jumping and not forest and g.players[multiplayer.get_unique_id()].ground:
			sounds.play("jump")
	elif net.names.size() == 1:
		return
	jumping = false
	if forest:
		race_step(g, cmd, dt)
	else:
		net.step(cmd, dt)


func follow(dt):
	var s = net.game.players[multiplayer.get_unique_id()]
	landing.visible = not s.ground and s.climb < 0
	if landing.visible:
		var below = net.game.course.surface(s.pos)
		landing.visible = not forest or below.y > 0
		landing.position = Vector3(s.pos.x, below.y + 0.10, s.pos.z)
		landing.basis = Basis(Quaternion(Vector3.UP, (Vector3.UP - below.slope).normalized()))
	# Smooth the crouch without trailing behind the player or inheriting animation bob.
	var crouch = s.ground and s.slide and s.climb < 0
	eye_height = lerpf(eye_height, SLIDE_HEIGHT if crouch else EYE_HEIGHT, 1 - exp(-16 * dt))
	camera.position = s.pos + Vector3.UP * eye_height
	var look_back = PI if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) else 0.0
	camera.rotation = Vector3(pitch, yaw + look_back, 0)


func feedback(s, g):
	if s.out > g.time and not dizzy:
		sounds.play("ouch")
	elif last_stash < g.stash:
		sounds.play("bank")
	elif last_bag < s.bag.size():
		sounds.play("pickup")
	elif last_perks != s.perks:
		sounds.play("perk")
		ui.toast("Perk upgraded!")
	last_perks = s.perks.duplicate()
	last_bag = s.bag.size()
	last_stash = g.stash
	dizzy = s.out > g.time


func _process(dt):
	time += dt
	var g = net.game
	sounds.set_wind(g.speed if forest and ui.screen == "run" else 0.0, dt)
	if not g:
		return
	if g.outcome or (ui.screen != "run" and net.names.size() == 1):
		return
	if forest:
		forest.animate(dt)
		var fov = 76 + g.speed * 0.26 + (3.5 if g.time < g.boost_end else 0)
		camera.fov = lerpf(camera.fov, fov, 1 - exp(-dt * 5))
		follow(dt)
		return
	yard.animate(dt, g)
	feedback(g.players[multiplayer.get_unique_id()], g)
	for id in actors.keys():
		var actor = actors[id]
		if not g.players.has(id):
			actor.queue_free()
			actors.erase(id)
			continue
		var s = g.players[id]
		actor.position = actor.position.lerp(s.pos, 1 - exp(-25 * dt))
		actor.rotation.y = lerp_angle(actor.rotation.y, atan2(-s.face.x, -s.face.z), minf(1, dt * 16))
		actor.animate(dt, s.vel.length(), s.ground, s.slide, s.glide, s.out > g.time)
		actor.cargo.visible = s.bag.size() > 0
		if actor.cargo.visible:
			actor.cargo.mesh = yard.acorns[int(g.golden(s.bag.back()))]
		var tag = actor.get_node("Nameplate")
		tag.text = net.names[id] + ("  •  Help!" if s.out > g.time else "")
		tag.modulate = Color("ff9776") if s.out > g.time else Color.WHITE
	if cat:
		var delta = g.cat - cat.position
		if delta.length() > 0.05:
			cat.rotation.y = atan2(-delta.x, -delta.z)
		cat.position = cat.position.lerp(g.cat, 1 - exp(-20 * dt))
		cat.animate(dt, delta.length() * 15)
	follow(dt)
