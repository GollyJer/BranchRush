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
var weather = preload("res://game/weather.gd").new()

var net = preload("res://game/network.gd").new()
var ui = preload("res://game/interface.gd").new()
var touch = preload("res://game/touch.gd").new()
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
var landing_dip = 0.0
var lean = 0.0
var steady = false
var last_ground = true
var last_cooldown = 0.0
var last_trap = 0.0
var last_vote = 0.0
var time = 0.0


func _ready():
	touch.main = self
	config.load("user://records.cfg")
	steady = config.get_value("settings", "steady", false)
	muted = config.get_value("settings", "mute", false)
	AudioServer.set_bus_mute(0, muted)
	add_child(sounds)
	net.name = "Network"
	net.course = course
	net.lobby_changed.connect(lobby)
	net.disconnected.connect(failed)
	net.started.connect(start_run)
	net.finished.connect(finish)
	net.message.connect(ui.toast)
	add_child(net)
	add_child(weather)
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
	if ui.preview and ui.preview.start:
		var mode = ui.preview.start
		if mode in Trial.NAMES:
			race(Trial.NAMES.find(mode))
		elif mode in ["Co-op", "Cat chase"]:
			solo(mode == "Cat chase")
		ui.preview.start = ""
		if net.game and not touch.enabled:
			ui.toast("Click to capture the mouse")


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
	g.ring_best = config.get_value("rings", g.mode, 0)
	g.best_splits = config.get_value("splits", g.mode, [])
	var file = FileAccess.open("user://trail%d.ghost" % level, FileAccess.READ)
	if file and file.get_double() == g.previous_best:
		var path = file.get_var()
		if path is PackedVector3Array:
			g.ghost = path
	launch_trail(g)


func launch_trail(g):
	camera.environment = weather.start(weather.pick(net.names.keys(), net.generation), g)
	forest = Forest.new()
	add_child(forest)
	forest.setup(g, weather.foliage)
	retry()


func retry():
	net.game.reset()
	touch.sliding = true
	new_best = false
	eye_height = EYE_HEIGHT
	ui.show_page("run")
	recenter()
	sounds.play("bank")
	forest.animate(0)
	weather.animate(0, net.game.players[1].pos)


func recenter():
	jumping = false
	lean = 0
	landing_dip = 0
	yaw = 0
	pitch = -0.29
	camera.fov = 76
	follow(0)


func race_step(g, cmd, dt):
	var falls = g.falls
	var checkpoint = g.checkpoint
	var count = g.collected.size()
	var rings = g.caught.size()
	var ground = g.players[1].ground
	g.tick(cmd, dt)
	if g.caught.size() > rings:
		sounds.play("ring", -8)
		if net.rally.active:
			net.rally.collect(g.caught.keys().back())
	if net.rally.active and g.outcome:
		g.outcome = ""
		net.rally.collect(-1)
		net.rally.regroup()
		recenter()
		return
	if g.falls != falls:
		recenter()
		sounds.play("ouch")
	elif g.outcome:
		new_best = not g.previous_best or g.time < g.previous_best
		if g.earned_crown():
			config.set_value("crowns", g.mode, true)
		if rings > g.ring_best:
			g.ring_best = rings
			config.set_value("rings", g.mode, rings)
		if new_best:
			config.set_value("best", g.mode + "1", g.time)
			config.set_value("splits", g.mode, g.splits.duplicate())
			g.best_splits = g.splits.duplicate()
			g.previous_best = g.time
			g.ghost = g.samples.duplicate()
			var file = FileAccess.open("user://trail%d.ghost" % g.index, FileAccess.WRITE)
			if file:
				file.store_double(g.time)
				file.store_var(g.ghost)
		config.save("user://records.cfg")
		sounds.play("win")
		ui.show_page("end")
		return
	if ground and not g.players[1].ground and g.players[1].vel.y > 7:
		sounds.play("jump", -12)
	if g.checkpoint != checkpoint:
		sounds.play("bank", -13)
	if count < g.collected.size():
		sounds.play("perk" if not g.streak else "pickup", -12, 1.0 + 0.12 * g.streak)
	if not ground and g.players[1].ground and falls == g.falls:
		land()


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
	weather.hide()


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
	yard.hide()
	online = true
	clear_actors()
	ui.show_page("lobby")


func start_run():
	var restarting = yard.visible and not online and ui.screen == "pause"
	touch.sliding = false
	clear_forest()
	clear_actors()
	var g = net.game
	if net.rally.active:
		yard.hide()
		launch_trail(g)
	else:
		var sky = weather.choice if restarting else weather.pick(net.names.keys(), net.generation)
		camera.environment = weather.start(sky)
		yard.show()
	for id in net.names:
		if id == multiplayer.get_unique_id():
			continue
		var squirrel = Critter.new()
		add_child(squirrel)
		var s = g.players[1 if forest else id]
		squirrel.setup(net.names.keys().find(id) if forest else s.slot)
		squirrel.position = s.pos
		squirrel.visible = not forest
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
	if forest:
		return
	if g.mode == "Cat chase":
		cat = Critter.new()
		add_child(cat)
		cat.setup(1, true)
		cat.position = g.cat
	last_bag = 0
	last_ground = true
	last_cooldown = 0
	last_trap = 0
	last_vote = 0
	lean = 0
	landing_dip = 0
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
	if net.rally.active:
		sounds.play("win" if g.outcome == "Crew victory!" else "ouch")
		ui.show_page("end")
		return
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
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_instance_valid(ui):
		if ui.screen == "home":
			get_tree().quit()
		elif ui.screen in ["run", "pause", "controls"]:
			ui.show_page("run" if ui.screen == "pause" else "pause")
		else:
			home()
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(touch) and touch.main:
		touch.reset()
	if (
		what == NOTIFICATION_APPLICATION_FOCUS_OUT
		and is_instance_valid(ui)
		and ui.screen == "run"
		and net.names.size() == 1
	):
		jumping = false
		ui.show_page("pause")


func toggle_steady():
	steady = not steady
	config.set_value("settings", "steady", steady)
	config.save("user://records.cfg")
	ui.toast("Steady camera" if steady else "Dynamic camera")
	if ui.screen == "pause":
		ui.show_page("pause")


func _input(event):
	if not touch.enabled or ui.screen != "run" or not net.game:
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		touch.handle(event, ui.size)
		get_viewport().set_input_as_handled()


func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_T and forest and not net.rally.active and ui.screen == "end":
			retry()
			return
		if event.keycode == KEY_V and ui.screen == "run":
			toggle_steady()
			return
		if event.keycode == KEY_F11:
			var win = get_window()
			win.mode = (
				Window.MODE_WINDOWED if win.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
			)
		if event.keycode == KEY_M:
			toggle_audio()
			if ui.screen in ["home", "pause"]:
				ui.show_page(ui.screen)
		if event.keycode == KEY_ESCAPE or (ui.web and event.keycode == KEY_P):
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
	if touch.enabled and event is InputEventMouse:
		return
	if ui.preview and not touch.enabled and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		if event is InputEventMouseButton and event.pressed:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		if event is InputEventMouse:
			return
	if forest and event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_R:
				net.game.respawn(net.game.started)
				recenter()
			KEY_T:
				if not net.rally.active:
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
				buy_perk(index)


func buy_perk(index):
	var g = net.game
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
	if net.rally.active:
		var last = ceili(-net.rally.elapsed)
		net.rally.tick(dt)
		if g.outcome:
			return
		if ceili(-net.rally.elapsed) < last and last > 0:
			sounds.play("click" if last > 1 else "bank")
		if net.rally.elapsed < 0 or ui.screen != "run":
			jumping = false
			return
	var cmd = Run.EMPTY.duplicate()
	if ui.screen == "run":
		var x = key(KEY_D, KEY_RIGHT) - key(KEY_A, KEY_LEFT)
		var z = key(KEY_S, KEY_DOWN) - key(KEY_W, KEY_UP)
		cmd.wish = Vector3(x, 0, z).normalized().rotated(Vector3.UP, yaw)
		cmd.slide = bool(key(KEY_CTRL, KEY_SHIFT))
		cmd.jump = jumping
		cmd.hold = Input.is_key_pressed(KEY_SPACE)
		if touch.enabled:
			if touch.axis != Vector2.ZERO:
				cmd.wish = Vector3(touch.axis.x, 0, touch.axis.y).rotated(Vector3.UP, yaw)
			cmd.hold = cmd.hold or touch.jump_id >= 0
			cmd.slide = cmd.slide or (touch.sliding and cmd.wish != Vector3.ZERO)
	elif net.names.size() == 1:
		return
	jumping = false
	if forest:
		race_step(g, cmd, dt)
	else:
		net.step(cmd, dt)


func follow(dt):
	var s = net.game.players[1 if forest else multiplayer.get_unique_id()]
	landing.visible = not s.ground and s.climb < 0
	if landing.visible:
		var below = net.game.course.surface(s.pos)
		landing.visible = not forest or below.y > 0
		landing.position = Vector3(s.pos.x, below.y + 0.10, s.pos.z)
		landing.basis = Basis(Quaternion(Vector3.UP, (Vector3.UP - below.slope).normalized()))
	# Smooth the crouch without trailing behind the player or inheriting animation bob.
	var crouch = s.ground and s.slide and s.climb < 0
	eye_height = lerpf(eye_height, SLIDE_HEIGHT if crouch else EYE_HEIGHT, 1 - exp(-16 * dt))
	landing_dip *= exp(-dt * 16)
	var sideways = s.vel.rotated(Vector3.UP, -yaw).x
	var target = clampf(sideways * 0.0024, -0.036, 0.036) if s.slide else 0.0
	lean = lerpf(lean, target, 1 - exp(-dt * 7))
	camera.position = s.pos + Vector3.UP * (eye_height - (0.0 if steady else landing_dip))
	var look_back = PI if not touch.enabled and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) else 0.0
	camera.rotation = Vector3(pitch, yaw + look_back, 0.0 if steady else lean)


func land():
	landing_dip = 0.13
	sounds.play("land", -8)


func feedback(s, g):
	if not last_ground and s.ground:
		land()
	if s.cooldown > last_cooldown:
		sounds.play("pounce")
	elif last_ground and not s.ground and s.vel.y > 4:
		sounds.play("bounce" if s.vel.y > 24 else "jump")
	if s.trap_ready > last_trap:
		sounds.play("trap")
	if g.vote_time > last_vote:
		sounds.play("bell")
	if dizzy and s.out <= g.time:
		sounds.play("perk")
	last_ground = s.ground
	last_cooldown = s.cooldown
	last_trap = s.trap_ready
	last_vote = g.vote_time
	if s.out > g.time and not dizzy:
		sounds.play("ouch")
	elif last_stash < g.stash:
		sounds.play("bank")
	elif last_bag < s.bag.size():
		sounds.play("pickup", -9, 1.0 + 0.065 * s.bag.size())
	elif last_bag > s.bag.size() and s.out <= g.time:
		sounds.play("throw", -11)
	elif last_perks != s.perks:
		sounds.play("perk")
		ui.toast("Perk upgraded!")
	last_perks = s.perks.duplicate()
	last_bag = s.bag.size()
	last_stash = g.stash
	dizzy = s.out > g.time


func _process(dt):
	if ui.web and ui.screen == "run" and touch.enabled and ui.size.y > ui.size.x:
		ui.show_page("pause")
	time += dt
	var g = net.game
	var wind = 0.0
	if g and not g.outcome and ui.screen == "run":
		wind = g.speed if forest else g.players[multiplayer.get_unique_id()].vel.length()
	sounds.set_wind(wind, dt)
	if not g:
		return
	if g.outcome or (ui.screen != "run" and net.names.size() == 1):
		return
	weather.animate(dt, g.players[1 if forest else multiplayer.get_unique_id()].pos)
	if forest:
		forest.animate(dt)
		if net.rally.active:
			show_crew(dt, g.players[1].pos)
		var fov = 76 + g.speed * 0.26 + (3.5 if g.time < g.boost_end else 0)
		camera.fov = lerpf(camera.fov, 76.0 if steady else fov, 1 - exp(-dt * 5))
		follow(dt)
		return
	yard.animate(dt, g)
	var zoom = 0.0 if steady else clampf((wind - 10) * 0.38, 0, 8)
	camera.fov = lerpf(camera.fov, 70.0 + zoom, 1 - exp(-dt * 5))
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
		if g.mode == "Tag" and id == g.hunter:
			tag.text = "CHASER  •  " + net.names[id]
			tag.modulate = Color("ff6555")
	if cat:
		var delta = g.cat - cat.position
		if delta.length() > 0.05:
			cat.rotation.y = atan2(-delta.x, -delta.z)
		cat.position = cat.position.lerp(g.cat, 1 - exp(-20 * dt))
		cat.animate(dt, delta.length() * 15)
	follow(dt)


func show_crew(dt, here):
	for id in actors.keys():
		var actor = actors[id]
		if not net.names.has(id):
			actors.erase(id)
			actor.queue_free()
			continue
		var target = net.rally.poses.get(id, here)
		var delta = target - actor.position
		if delta.length() > 7:
			actor.position = target
		else:
			actor.position = actor.position.lerp(target, 1 - exp(-dt * 19))
		var distance = actor.position.distance_to(here)
		actor.visible = distance > 2.8 and distance < 66
		if actor.visible:
			actor.rotation.y = (
				lerp_angle(actor.rotation.y, atan2(-delta.x, -delta.z), minf(1, dt * 9))
				if delta.length() > 0.15
				else actor.rotation.y
			)
			actor.animate(dt, delta.length() * 12)
