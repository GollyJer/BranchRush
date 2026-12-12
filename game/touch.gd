extends RefCounted

# Keep one owner per thumb so jumping never interrupts a turn or a slide.
var enabled = OS.has_feature("android") or "--touch" in OS.get_cmdline_user_args()
var move_id = -1
var look_id = -1
var jump_id = -1
var axis = Vector2.ZERO
var sliding = false
var pressed = {}
var main


func reset():
	move_id = -1
	look_id = -1
	jump_id = -1
	axis = Vector2.ZERO
	pressed.clear()
	main.jumping = false


func stick(size):
	return Vector2(178, size.y - 167)


func controls(size):
	var w = size.x
	var h = size.y
	var items = {
		"Jump": Vector3(w - 148, h - 144, 76),
		"Slide": Vector3(w - 315, h - 114, 58),
		"Pause": Vector3(w - 284, 67, 43),
	}
	if main.forest:
		items["Reset"] = Vector3(360, 67, 44)
	else:
		var g = main.net.game
		var id = main.multiplayer.get_unique_id()
		items["Throw"] = Vector3(w - 145, h - 295, 52)
		items["Turn"] = Vector3(340, h - 110, 47)
		if g.hunter == id:
			items["Pounce"] = Vector3(w - 286, h - 263, 57)
			items["Trap"] = Vector3(w - 407, h - 221, 47)
		if g.mode == "Saboteur" and g.players[id].pos.distance_to(g.HOME) < 6 and g.vote_time <= g.time:
			items["Bell"] = Vector3(335, h - 230, 48)
	return items


func set_axis(pos, size):
	var offset = pos - stick(size)
	axis = offset.normalized() if offset.length() > 15 else Vector2.ZERO


func handle(event, size):
	if event is InputEventScreenDrag:
		if event.index == move_id:
			set_axis(event.position, size)
		elif event.index == look_id:
			main.yaw -= event.relative.x * 0.0048
			main.pitch = clampf(main.pitch - event.relative.y * 0.0042, -1.5, 1.5)
		return
	var id = event.index
	if not event.pressed or event.canceled:
		if id == move_id:
			move_id = -1
			axis = Vector2.ZERO
		if id == look_id:
			look_id = -1
		if id == jump_id:
			jump_id = -1
		pressed.erase(id)
		return
	var p = event.position
	var g = main.net.game
	if not main.forest:
		if g.vote_time > g.time and absf(p.x - size.x / 2) < 190:
			var row = floori((p.y - 150) / 52)
			if row >= 0 and row < g.players.size():
				main.net.act("vote", g.players.keys()[row])
				return
		if absf(p.x - size.x / 2) < 192 and p.y >= size.y - 100:
			main.buy_perk(clampi(floori((p.x - size.x / 2 + 192) / 128), 0, 2))
			return
	var items = controls(size)
	for action in items:
		var a = items[action]
		if p.distance_to(Vector2(a.x, a.y)) > a.z + 6:
			continue
		pressed[id] = action
		match action:
			"Jump":
				jump_id = id
				main.jumping = true
			"Slide":
				sliding = not sliding
			"Pause":
				main.ui.show_page("pause")
			"Reset":
				g.respawn(g.started)
				main.recenter()
			"Turn":
				main.yaw += PI
			"Throw", "Pounce":
				main.net.act(action.to_lower(), main.yaw)
			"Trap", "Bell":
				main.net.act(action.to_lower())
		return
	if p.x < size.x * 0.38 and p.y > size.y * 0.46 and move_id == -1:
		move_id = id
		set_axis(p, size)
	elif look_id == -1:
		look_id = id


func draw(ui):
	var pos = stick(ui.size)
	var mint = Color("6ef5d3")
	var dark = Color("072c30bf")
	ui.draw_circle(pos, 107, dark)
	ui.draw_arc(pos, 104, 0, TAU, 72, Color("fff1cfa5"), 3, true)
	for v in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		var tip = pos + v * 93
		var side = v.orthogonal() * 10
		ui.draw_polyline(
			PackedVector2Array([tip - v * 11 - side, tip, tip - v * 11 + side]), ui.PAPER, 4, true
		)
	ui.draw_circle(pos + axis * 65, 40, mint if move_id >= 0 else Color("fff1cfba"), true, -1, true)
	var items = controls(ui.size)
	for action in items:
		var a = items[action]
		var center = Vector2(a.x, a.y)
		var active = sliding if action == "Slide" else pressed.values().has(action)
		var fill = ui.GOLD if action == "Jump" else dark
		if active:
			fill = mint
		ui.draw_circle(center, a.z, fill, true, -1, true)
		ui.draw_arc(center, a.z - 2, 0, TAU, 56, ui.PAPER, 3, true)
		var ink = ui.PAPER if fill == dark else ui.INK
		if action == "Pause":
			for d in [-1, 1]:
				ui.draw_rect(Rect2(center + Vector2(d * 10 - 4, -15), Vector2(8, 30)), ink)
		else:
			var word = "Sliding" if action == "Slide" and sliding else action
			ui.text_at(word, a.x - a.z, a.y + 8, 29 if action == "Jump" else 22, ink, a.z * 2)
