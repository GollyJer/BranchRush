extends Control

const INK = Color("0b2453")
const PAPER = Color("fff1cf")
const GOLD = Color("ffc444")
const PRIMARY = Color("1959cf")
const SKY = Color("78d4ff")
const NIGHT = Color("0b2453f5")
const Trial = preload("res://game/trial.gd")
const COVER = preload("res://assets/title.png")
const Run = preload("res://game/run.gd")
const Critter = preload("res://game/critter.gd")
var title_font = FontVariation.new()
var font = FontVariation.new()
var main
var net
var screen = ""
var canvas
var hint = ""
var expires = 0
var cat_enabled = false
var mode_index = 0
var address = "127.0.0.1"
var panel
var web = OS.has_feature("web")
var preview
var pointer_listener
var mobile: bool:
	get:
		return main.touch.enabled


func setup(root):
	main = root
	net = root.net
	if web:
		preview = JavaScriptBridge.get_interface("window").branchRushPreview
		# Escape may be consumed by the browser when it releases the mouse.
		pointer_listener = JavaScriptBridge.create_callback(on_pointer_change)
		JavaScriptBridge.get_interface("document").addEventListener("pointerlockchange", pointer_listener)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	title_font.base_font = preload("res://assets/Bricolage.ttf")
	var ts = TextServerManager.get_primary_interface()
	title_font.variation_opentype = {
		ts.name_to_tag("wght"): 800, ts.name_to_tag("wdth"): 92, ts.name_to_tag("opsz"): 64
	}
	font.base_font = preload("res://assets/Nunito.ttf")
	font.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 850}
	show_page("home")


func toast(text):
	hint = text
	expires = Time.get_ticks_msec() + 3100


func style(color, radius = 18, depth = 4):
	var box = StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.shadow_color = Color("031339bc")
	box.shadow_size = 1 if depth else 0
	box.shadow_offset = Vector2(0, depth)
	return box


func label(text, y, pt = 23, color = PAPER, x = 0, width = 440):
	var l = Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", pt)
	l.position = Vector2(x, y)
	l.size = Vector2(width, pt + 12)
	panel.add_child(l)
	return l


func button(text, y, callback, color = PAPER, x = 42, w = 356, h = 57):
	var b = Button.new()
	b.text = text
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 24 if h >= 52 else 19)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var fill = color
		if state == "hover":
			fill = color.lightened(0.15)
		elif state == "pressed":
			fill = color.darkened(0.14)
		elif state == "disabled":
			fill = Color("675c69")
		var box = style(fill, 12, 1 if state == "pressed" else 5)
		if state == "focus":
			box = style(Color.TRANSPARENT, 12, 0)
			box.set_border_width_all(2)
			box.border_color = Color.WHITE
		b.add_theme_stylebox_override(state, box)
		b.add_theme_color_override("font_" + state + "_color", PAPER if color == PRIMARY else INK)
	b.add_theme_color_override("font_color", PAPER if color == PRIMARY else INK)
	b.add_theme_color_override("font_disabled_color", Color("cfc4b7"))
	panel.add_child(b)
	b.position = Vector2(x, y)
	b.size = Vector2(w, h)
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.pressed.connect(
		func():
			main.sounds.play("click")
			callback.call()
	)
	return b


func field(value, placeholder, y, on_change):
	var entry = LineEdit.new()
	entry.placeholder_text = placeholder
	entry.text = value
	entry.position = Vector2(42, y)
	entry.size = Vector2(356, 47)
	entry.max_length = 64
	entry.add_theme_font_override("font", font)
	entry.add_theme_font_size_override("font_size", 21)
	entry.add_theme_color_override("font_color", PAPER)
	entry.add_theme_stylebox_override("normal", style(INK, 10, 0))
	entry.alignment = HORIZONTAL_ALIGNMENT_CENTER
	entry.text_changed.connect(on_change)
	panel.add_child(entry)


func show_page(page):
	screen = page
	main.touch.reset()
	if web:
		var game_canvas = JavaScriptBridge.get_interface("document").getElementById("canvas")
		var title = net.game.mode if page == "run" else page.capitalize()
		game_canvas.setAttribute("aria-label", "Branch Rush • " + title)
		if preview:
			preview.mode = net.game.mode if net.game else ""
	Input.mouse_mode = (
		Input.MOUSE_MODE_CAPTURED
		if page == "run" and not mobile and not (preview and preview.start)
		else Input.MOUSE_MODE_VISIBLE
	)
	if canvas:
		canvas.hide()
		canvas.queue_free()
	canvas = Control.new()
	canvas.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(canvas)
	canvas.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if page == "run":
		return
	panel = Panel.new()
	canvas.add_child(panel)
	panel.size = Vector2(440, 636)
	panel.add_theme_stylebox_override("panel", style(NIGHT, 30, 6))
	if page == "home":
		panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		for word in [["BRANCH", 14, PAPER, 99], ["RUSH", 86, GOLD, 148]]:
			var l = label(word[0], word[1], word[3], word[2], -44, 528)
			l.add_theme_font_override("font", title_font)
			l.add_theme_color_override("font_outline_color", INK)
			l.add_theme_constant_override("outline_size", 9)
			l.add_theme_color_override("font_shadow_color", INK)
			l.add_theme_constant_override("shadow_offset_y", 9)
			l.add_theme_constant_override("shadow_outline_size", 10)
			l.pivot_offset = Vector2(264, 60)
			l.rotation = -0.07
		button("Time trials", 275, show_page.bind("trails"), GOLD)
		if web:
			button("Backyard solo", 345, show_page.bind("solo"), PRIMARY)
			button("How to play", 415, show_page.bind("guide"))
			button("Download for multiplayer", 486, downloads, PRIMARY, 42, 356, 46)
		else:
			button("Play with friends", 345, show_page.bind("online"), PRIMARY)
			button("Backyard solo", 415, show_page.bind("solo"))
			button("How to play", 486, show_page.bind("guide"), PRIMARY, 42, 356, 46)
		button("Sound  " + ("off" if main.muted else "on"), 547, toggle_audio, PAPER, 42, 171, 46)
		if web:
			button("Use mouse" if mobile else "Use touch", 547, switch_input, PAPER, 227, 171, 46)
		else:
			button("Quit", 547, get_tree().quit, PAPER, 227, 171, 46)
		return
	var back = show_page.bind("home")
	var host = multiplayer.is_server()
	if net.rally.active and page == "end":
		rally_results(host)
		return
	if main.forest and page == "end":
		var g = net.game
		heading(g.mode)
		label("Trail crown!" if g.earned_crown() else g.outcome, 97, 33, GOLD)
		label(stamp(g.time), 151, 53)
		label("New personal best!" if main.new_best else "Best    " + stamp(g.previous_best), 232, 22, GOLD)
		label("%d / %d rings    •    Resets  %d" % [g.caught.size(), g.rings.size(), g.falls], 278, 20)
		label("Crown    Gold + every ring + no resets", 310, 17, GOLD)
		label("Gold   %ds     Silver   %ds     Bronze   %ds" % Trial.MEDALS[g.index], 339, 17)
		button("Race your ghost" if mobile else "Race your ghost    [T]", 385, main.retry, GOLD)
		button(
			"Next trail" if g.index < 2 else "Choose trail",
			462,
			main.race.bind(g.index + 1) if g.index < 2 else trail_select,
			PRIMARY
		)
		button("Main menu", 545, main.home, PAPER, 42, 356, 48)
		return
	match page:
		"guide":
			heading("How to play")
			label("Time trials", 104, 26, GOLD)
			label(
				"Race the clock from branch to branch.\nFly through rings for a burst of speed.\nJump at the gold arrows or take a\nlower limb where the trail forks.",
				155,
				19
			)
			label(
				(
					"Left stick to run   •   Swipe to look\nTap Jump at the last arrow\nTap Slide to change stance"
					if mobile
					else "WASD   Run      Mouse   Steer\nShift   Slide      Space   Jump\nR   Checkpoint      T   Restart"
				),
				292,
				20,
				GOLD
			)
			button("Backyard controls", 445, show_page.bind("help"), PRIMARY)
		"trails":
			heading("Time trials")
			label("Crown    Gold + every ring + no resets", 90, 18)
			for i in 3:
				var best = main.record(Trial.NAMES[i], 1)
				var status = (
					Trial.medal(i, best) + "   " + stamp(best)
					if best
					else "Gold   %ds" % Trial.MEDALS[i][0]
				)
				button(Trial.NAMES[i], 145 + i * 125, main.race.bind(i), GOLD if i == 0 else PRIMARY)
				var mark = (
					"Crowned"
					if main.config.get_value("crowns", Trial.NAMES[i], false)
					else (
						"%d/%d rings"
						% [main.config.get_value("rings", Trial.NAMES[i], 0), Trial.ring_count(i)]
					)
				)
				label(
					["Wild", "Steep", "Expert"][i] + "    •    " + status + "    •    " + mark,
					211 + i * 125,
					17
				)
		"solo":
			heading("Solo run")
			label("Autumn backyard", 110, 28)
			label("Bank 45 acorns in 10 minutes.\nBeat your fastest time.", 160, 22)
			var best = main.record("Cat chase" if cat_enabled else "Co-op", 1)
			label("Best   " + (stamp(best) if best else "—"), 254, 23, GOLD)
			button("House cat     " + ("On" if cat_enabled else "Off"), 321, toggle_cat, PRIMARY)
			button("Start run", 432, main.solo.bind(cat_enabled), GOLD)
		"online":
			heading("Play together")
			label("Your name", 97, 18)
			field(net.nickname, "Squirrel name", 132, func(v): net.nickname = v.strip_edges().left(16))
			if net.steam:
				button("Host on Steam", 206, connect_to.bind("steam"), PRIMARY)
				label("Join friends through Steam invites.", 271, 18)
			else:
				label("Direct play", 208, 25, GOLD)
				label("One player hosts. Everyone else enters\nthe host’s IP address below.", 253, 18)
			button("Host direct game", 333, connect_to.bind("host"), GOLD)
			field(address, "Host IP address", 415, func(v): address = v.strip_edges())
			button("Join direct game", 475, connect_to.bind("join"), PAPER, 42, 356, 46)
		"connecting":
			heading("Connecting…")
			back = main.home
		"lobby":
			heading("The crew")
			label("%d / 8 squirrels" % net.names.size(), 85, 20, GOLD)
			var i = 0
			for id in net.names:
				label(net.names[id] + ("  (host)" if id == 1 else ""), 115 + i * 23, 18, PAPER)
				i += 1
			var rule = (
				{
					"Co-op": "1–8   •   Fill the stash together",
					"Cat chase": "1–8   •   Gather acorns and dodge the cat",
					"Tag": "2–8   •   One chaser against the crew",
					"Saboteur": "4–8   •   Unmask the hidden chaser"
				}
				. get(net.mode, "2–8   •   Get all rings and finish in 90s")
			)
			label(rule, 308, 17, GOLD)
			if host:
				button("Mode    " + net.mode + "   ›", 351, next_mode, PRIMARY, 30, 380, 46)
				if net.lobby:
					button(
						"Invite on Steam",
						415,
						func(): net.steam.activateGameOverlayInviteDialog(net.lobby),
						PAPER,
						42,
						356,
						46
					)
				else:
					var addresses = Array(IP.get_local_addresses()).filter(
						func(a):
							return (
								a.begins_with("192.168.") or a.begins_with("10.") or a.begins_with("172.")
							)
					)
					label("Host   " + addresses[0] if addresses else "Direct game   /   UDP 27483", 414, 18)
				var minimum = (
					4
					if net.mode == "Saboteur"
					else (2 if net.mode == "Tag" or net.mode in net.rally.MODES else 1)
				)
				var start = button(
					"Start run" if net.names.size() >= minimum else "Waiting for %d players" % minimum,
					477,
					net.begin,
					GOLD
				)
				start.disabled = net.names.size() < minimum
			else:
				label(net.mode, 393, 24, GOLD)
				label("Waiting for the host", 466, 20)
			back = main.home
		"help", "controls":
			if main.forest:
				heading("Trail guide")
				var lines = [
					"WASD or arrows to run. Mouse to steer.",
					"Hold Shift to slide and build speed.",
					"Jump at the gold marks with Space.",
					"Steer in the air to line up a landing.",
					"Five acorns give you a burst of speed.",
					"Teal flags mark the next checkpoint.",
					"R   Return to checkpoint",
					"T   Restart the clock and run"
				]
				if mobile:
					lines[0] = "Left stick to run. Swipe to look."
					lines[1] = "Tap Slide to switch stance."
					lines[2] = "Tap Jump at the last gold mark."
					lines[6] = "Reset returns to your checkpoint."
					lines[7] = "Pause to restart the clock and run."
				lines[3] = "Fly through gold rings for a boost."
				if net.rally.active:
					lines[4] = "Collect every ring together in 90 seconds."
					lines[7] = "One runner must also cross the finish."
				for i in lines.size():
					label(lines[i], 108 + 49 * i, 19, PAPER if i < 6 else GOLD)
				button("Back", 555, show_page.bind("pause"), PAPER, 42, 356, 48)
				return
			heading("Backyard guide")
			back = show_page.bind("guide")
			label(
				"Collect acorns by running through them.\nReturn to the teal ring to bank your haul.\nGolden acorns count for three.",
				89,
				19
			)
			var lines = [
				"WASD / arrows    Move     •     Mouse    Look",
				"Ctrl / Shift    Slide     •     Space    Jump",
				"Q    Quick turn     •     Right click    Look back",
				"E    Throw     •     1 / 2 / 3    Buy perks",
				"Tap Bell to call a vote" if mobile else "B    Ring the bell at home to start a vote",
				"Esc   Menu    •    M   Sound    •    F11   Fullscreen"
			]
			if mobile:
				lines = [
					"Left stick to move   •   Swipe to look",
					"Tap Slide to toggle   •   Tap Jump to leap",
					"Turn spins you around",
					"Tap Throw to toss an acorn",
					"Tap a perk at the bottom to buy it",
					"Tap Bell at home to call a vote"
				]
			if web:
				lines[4] = "Bank golden acorns for three points."
				lines[5] = "Tap pause for settings" if mobile else "P    Pause     •     M    Sound"
			for i in lines.size():
				label(lines[i], 191 + i * 35, 17, GOLD)
			label(
				(
					"Run into a trunk to climb or bounce on a\nmushroom. Turn on the house cat for\na chase through the canopy."
					if web
					else "Run into a trunk to climb or bounce on a\nmushroom. Tag a dizzy friend or bank a\ngolden acorn to bring them back."
				),
				423,
				19
			)
			if page == "controls":
				back = show_page.bind("pause")
		"pause":
			heading("Paused" if net.names.size() == 1 and not net.rally.active else "Run in progress")
			if mobile:
				button(
					"Steady camera  " + ("on" if main.steady else "off"),
					93,
					main.toggle_steady,
					PRIMARY,
					42,
					356,
					48
				)
			else:
				label("V in game    •    Steady camera " + ("on" if main.steady else "off"), 102, 18)
			button("Resume", 165, show_page.bind("run"), GOLD)
			button("How to play", 243, show_page.bind("controls"))
			button("Sound  " + ("off" if main.muted else "on"), 321, toggle_audio)
			if net.rally.active and host:
				button("Return crew to lobby", 405, main.return_lobby, PRIMARY)
			elif net.names.size() == 1 and not net.rally.active:
				button("Restart", 401, main.retry if main.forest else net.begin, PRIMARY)
				if main.forest:
					button("Choose trail", 475, trail_select, PRIMARY, 42, 356, 46)
			back = main.home
		"end":
			heading("Run complete")
			var g = net.game
			label(g.outcome, 122, 26, GOLD)
			label("Winter stash    %d / %d" % [g.stash, g.goal], 192)
			label(stamp(g.time), 239, 44)
			if g.hunter:
				label("Chaser   " + net.names.get(g.hunter, "—"), 307, 19)
			elif main.new_best:
				label("New personal best!", 307, 19, GOLD)
			if g.starting_count > 1:
				var row = 0
				var titles = {"banked": "Stash points", "rescues": "Rescues", "knocks": "Catches"}
				for key in ["banked", "rescues", "knocks"]:
					var leader = 0
					for id in g.players:
						if g.players[id].get(key, 0) > g.players.get(leader, {}).get(key, 0):
							leader = id
					if leader:
						label(
							(
								"%s    %d    •    %s"
								% [titles[key], g.players[leader][key], net.names.get(leader, "Squirrel")]
							),
							332 + row * 22,
							16,
							GOLD
						)
						row += 1
			if host:
				button("Run again", 413, net.begin, GOLD)
				if net.names.size() > 1 or main.online:
					button("Back to lobby", 485, main.return_lobby, PRIMARY, 42, 356, 45)
			else:
				label("Waiting for the host", 443, 20)
			back = main.home
	button("Leave game" if page in ["pause", "end", "lobby"] else "Back", 555, back, PAPER, 42, 356, 48)


func on_pointer_change(_args):
	if screen == "run" and not mobile and not JavaScriptBridge.get_interface("document").pointerLockElement:
		show_page("pause")


func downloads():
	OS.shell_open("https://github.com/GollyJer/BranchRush/releases/latest")


func switch_input():
	main.touch.enabled = not mobile
	show_page("home")


func trail_select():
	main.home()
	show_page("trails")


func connect_to(kind):
	if net.nickname.is_empty():
		net.nickname = "Hazel"
	show_page("connecting")
	if kind == "join":
		net.join_address(address)
	else:
		net.host(kind == "steam")


func heading(text):
	var l = label(text, 24, 41, GOLD)
	l.add_theme_font_override("font", title_font)


func toggle_cat():
	cat_enabled = not cat_enabled
	show_page("solo")


func toggle_audio():
	main.toggle_audio()
	show_page(screen)


func next_mode():
	var modes = ["Co-op"] + net.rally.MODES + Run.MODES.slice(1)
	mode_index = (modes.find(net.mode) + 1) % modes.size()
	net.mode = modes[mode_index]
	net.update_lobby()


func stamp(t):
	return "%d:%02d.%02d" % [int(t / 60), int(t) % 60, int(t * 100) % 100]


func _process(_dt):
	if is_instance_valid(panel) and screen != "run":
		panel.position = Vector2(
			maxf(16, 0.23 * size.x - 220) if not net.game else size.x / 2 - 220, size.y / 2 - 318
		)
	queue_redraw()


func card(rect, color = NIGHT):
	draw_style_box(style(color, 16, 2), rect)


func text_at(value, x, y, pt = 20, color = PAPER, width = -1):
	var align = HORIZONTAL_ALIGNMENT_CENTER if width > 0 else HORIZONTAL_ALIGNMENT_LEFT
	draw_string(font, Vector2(x, y), value, align, width, pt, color)


func _draw():
	if not net.game:
		var scale_factor = maxf(size.x / COVER.get_width(), size.y / COVER.get_height())
		var art = COVER.get_size() * scale_factor
		draw_texture_rect(COVER, Rect2((size - art) * 0.5, art), false)
		for i in 54:
			var phase = main.time * 0.65 + i
			var p = Vector2(
				fposmod(17 * i * 67 + sin(phase) * 25, size.x), fposmod(223 * i - main.time * 13, size.y)
			)
			draw_circle(p, 1.6 + sin(phase), Color(1, 0.87, 0.48, 0.35 + 0.28 * cos(phase)))
	elif screen == "run":
		if main.forest:
			trail_hud(net.game)
		else:
			hud(net.game)
		var opening = not net.game.started if main.forest else net.game.time < 4.0
		if opening:
			var sky = main.weather.SKIES[main.weather.choice]
			var y = 96 if main.forest or not mobile else 155
			card(Rect2(size.x / 2 - 135, y, 270, 39))
			text_at(sky.label, size.x / 2 - 135, y + 26, 19, PAPER, 270)
		if mobile:
			main.touch.draw(self)
	elif net.game:
		draw_rect(Rect2(Vector2.ZERO, size), Color("23193480"))
	if Time.get_ticks_msec() < expires:
		card(Rect2(size.x / 2 - 245, 16, 490, 52))
		text_at(hint, size.x / 2 - 240, 50, 21, GOLD, 480)


func hud(g):
	var id = multiplayer.get_unique_id()
	var s = g.players[id]
	var chaser = id == g.hunter
	var mid = size.x / 2
	var bottom = size.y - 22
	card(Rect2(24, 22, 276, 91))
	text_at("Winter stash", 42, 56, 22)
	text_at("%d / %d" % [g.stash, g.goal], 188, 56, 20, GOLD, 98)
	draw_rect(Rect2(43, 73, 238, 15), Color("5a4756"))
	draw_rect(Rect2(43, 73, 238 * minf(1.0, float(g.stash) / g.goal), 15), GOLD)
	card(Rect2(mid - 103, 20, 206, 64))
	text_at(stamp(g.time), mid - 102, 52, 26, PAPER, 204)
	text_at("of 10:00", mid - 100, 73, 15, GOLD, 200)
	var status = "%d / %d carried" % [s.bag.size(), g.capacity(s)]
	if s.out > g.time:
		status = "Dizzy!   %ds" % ceili(s.out - g.time)
	elif chaser:
		status = "Chaser    •    %d carried" % s.bag.size()
	var status_y = 211 if mobile else bottom
	card(Rect2(24, status_y - 86, 276, 86))
	text_at(status, 42, status_y - 52, 23, GOLD)
	text_at("%d m/s    •    %d perk points" % [s.vel.length(), s.points], 42, status_y - 20, 18)
	card(Rect2(mid - 192, bottom - 74, 384, 74) if mobile else Rect2(size.x - 400, bottom - 61, 376, 61))
	for i in 3:
		var title = ["Speed", "Jump", "Traps" if chaser else "Carry"][i]
		var price = g.cost(s, i)
		var x = mid - 186 + i * 128 if mobile else size.x - 391 + i * 121
		text_at(
			title if mobile else "%d  %s" % [i + 1, title],
			x,
			bottom - (42 if mobile else 35),
			18,
			PAPER,
			116
		)
		text_at(
			"MAX" if s.perks[i] == 3 else "%d pts" % price,
			x,
			bottom - 12,
			16,
			GOLD if price <= s.points else PAPER,
			116
		)
	radar(g, s)
	var tip = ""
	if g.time < 10:
		tip = "Collect acorns and return to the teal ring"
		if g.mode == "Tag":
			tip = "Avoid " + net.names.get(g.hunter, "the chaser") + "!"
		elif g.mode == "Saboteur":
			tip = "One of you is a flying squirrel. Watch the skies!"
		elif g.mode == "Cat chase":
			tip = "Fill the stash and stay ahead of the cat!"
	elif g.time < 18:
		tip = (
			"Swipe to look   •   Tap Slide to tuck   •   Tap Turn to reverse"
			if mobile
			else "Hold Ctrl to slide downhill   •   Space to jump   •   Q to turn"
		)
	elif s.bag.size() == g.capacity(s):
		tip = (
			"Full paws! Return to the teal ring or tap Throw"
			if mobile
			else "Full paws! Return to the teal ring or press E to throw"
		)
	elif s.pos.y < 1:
		tip = "Bounce on a mushroom or run into a trunk to climb"
	elif g.mode == "Saboteur" and s.pos.distance_to(g.HOME) < 6 and g.time >= g.bell_ready:
		tip = "Tap Bell to call a vote" if mobile else "B    Ring the bell to call a vote"
	if chaser:
		tip = (
			(
				"Hold Jump to glide   •   Pounce %s   •   Trap %s"
				if mobile
				else "Hold Space to glide   •   Click to pounce %s   •   F trap %s"
			)
			% [cooldown(s.cooldown - g.time), cooldown(s.trap_ready - g.time)]
		)
		if g.mode == "Saboteur":
			card(Rect2(24, 223 if mobile else 124, 276, 44))
			var action = (
				"Bank to steal up to 2"
				if g.time >= g.siphon_ready
				else "Steal again in %ds" % ceili(g.siphon_ready - g.time)
			)
			text_at(action, 24, 252 if mobile else 153, 18, GOLD, 276)
	if g.mode == "Cat chase" and g.cat.distance_to(s.pos) < 12:
		tip = (
			"Cat close by!   •   Tap Turn to reverse"
			if mobile
			else "Cat close by!   •   Hold right click to look back"
		)
	if not chaser and s.bag.any(g.golden):
		text_at("Golden acorn   +3", 40, 241 if mobile else bottom - 102, 17, INK)
	if g.notice_until > g.time:
		tip = g.notice
	if s.out > g.time:
		tip = "A teammate can tag you or bank a golden acorn"
	if g.vote_time > g.time:
		draw_vote(g)
	elif tip and mobile:
		card(Rect2(mid - 280, 100, 560, 43))
		text_at(tip, mid - 280, 128, 18, PAPER, 560)
	elif tip:
		card(Rect2(mid - 320, bottom - 153, 640, 43))
		text_at(tip, mid - 320, bottom - 125, 19, PAPER, 640)


func cooldown(seconds):
	return "(" + str(ceili(seconds)) + "s)" if seconds > 0 else ""


func draw_vote(g):
	var vote_cast = g.votes.get(multiplayer.get_unique_id(), 0)
	var x = size.x / 2 - 183
	card(Rect2(x, 100, 366, 75 + g.players.size() * (52 if mobile else 28)))
	text_at(
		(
			("Tap a name to vote   %ds" if mobile else "Vote with number keys   %ds")
			% ceili(g.vote_time - g.time)
		),
		x,
		130,
		20,
		GOLD,
		366
	)
	var i = 0
	for id in g.players:
		i += 1
		text_at(
			"%d    %s%s" % [i, net.names[id], "    (your vote)" if id == vote_cast else ""],
			x + 26,
			131 + i * 52 if mobile else 143 + i * 28,
			18
		)


func radar(g, s):
	var center = Vector2(size.x - 118, 122)
	draw_circle(center, 93, NIGHT)
	draw_arc(center, 91, 0, TAU, 64, PAPER, 2, true)
	for path in g.course.paths:
		var line = PackedVector2Array()
		for p in path.points:
			line.append(center + Vector2(p.x, p.z).rotated(main.yaw) * 1.08)
		draw_polyline(line, Color("bd8661"), 5, true)
	draw_circle(center, 8, Color("4ad5b8"))
	for i in g.fruit:
		if g.fruit[i] <= g.time:
			var p = g.course.food[i]
			draw_circle(
				center + Vector2(p.x, p.z).rotated(main.yaw) * 1.08, 2.3 if g.golden(i) else 1.4, GOLD
			)
	for player in g.players.values():
		var point = Vector2(player.pos.x, player.pos.z).rotated(main.yaw) * 1.08
		var color = Color.WHITE if player == s else Color(Critter.SCARVES[player.slot])
		if player == s:
			var here = center + point.limit_length(86)
			draw_colored_polygon(
				PackedVector2Array(
					[
						here + Vector2(0, -9),
						here + Vector2(7, 7),
						here + Vector2(0, 4),
						here + Vector2(-7, 7)
					]
				),
				Color.WHITE
			)
		else:
			var here = center + point.limit_length(86)
			if g.mode == "Tag" and player == g.players.get(g.hunter):
				draw_circle(here, 8, Color("ff6666"))
				draw_arc(here, 11 + 2 * sin(6 * main.time), 0, TAU, 20, PAPER, 2)
			elif player.out > g.time:
				draw_circle(here, 8 + 2 * sin(main.time * 7), GOLD)
				text_at("+", here.x - 6, here.y + 5, 16, INK)
			else:
				draw_circle(here, 5, color)
	if g.mode == "Cat chase":
		draw_circle(center + Vector2(g.cat.x, g.cat.z).rotated(main.yaw) * 1.08, 6, Color("ff4444"))


func trail_hud(g):
	var mid = size.x / 2
	var bottom = size.y - 25
	var player = g.players[1]
	var d = -player.pos.z
	var t = clampf(d / g.distance, 0, 1)
	var rush = g.time < g.boost_end
	if g.ring_flash > g.time and not main.steady:
		var power = (g.ring_flash - g.time) / 0.7
		for i in 18:
			var a = i * TAU / 18 + 0.07 * sin(i * 4.0)
			var radius = Vector2(cos(a), sin(a)) * size
			var origin = size * 0.5 + radius * (0.21 + 0.54 * (1 - power))
			draw_line(
				origin, origin + radius * (0.025 * power), Color(1, 0.82, 0.21, power * 0.93), 4, true
			)
	if rush and not main.steady:
		for i in 30:
			var a = i * TAU / 30
			var v = Vector2(cos(a), sin(a)) * size * 0.79
			var start = 0.49 + fposmod(main.time * 1.5 + i * 0.149, 0.36)
			draw_line(
				size / 2 + v * start, size / 2 + v * (start + 0.093), Color(1, 0.95, 0.68, 0.26), 2, true
			)
	card(Rect2(24, 22, 254, 87))
	text_at(g.mode, 44, 56, 23, GOLD)
	var rally = net.rally
	var count = rally.owners.size() if rally.active else g.caught.size()
	text_at("%d m    •    %d/%d rings" % [maxi(d, 0), count, g.rings.size()], 44, 88, 18)
	var clock = maxf(0, rally.DURATION - maxf(0, rally.elapsed)) if rally.active else g.time
	card(Rect2(mid - 98, 22, 196, 62))
	text_at(stamp(clock), mid - 98, 65, 34, GOLD if rally.active and clock < 15 else PAPER, 196)
	card(Rect2(size.x - 197, 22, 173, 87))
	text_at("%d m/s" % roundi(g.speed), size.x - 197, 61, 28, SKY if rush else PAPER, 173)
	for i in 5:
		var pos = Vector2(size.x - 161 + i * 25, 84)
		draw_circle(pos, 7, SKY if rush else (GOLD if i < g.streak else Color("516d99")), true, -1, true)
	var start = Vector2(mid - 208, bottom - 14)
	draw_line(start, start + Vector2(416, 0), NIGHT, 10, true)
	draw_line(start, start + Vector2(416 * t, 0), GOLD, 5, true)
	for marker in g.checkpoints:
		draw_circle(start + Vector2(-416 * marker.z / g.distance, 0), 4, PAPER)
	for i in g.rings.size():
		var p = start + Vector2(-416 * g.rings[i].z / g.distance, -13)
		draw_circle(p, 5, NIGHT)
		draw_circle(
			p, 4, SKY if g.caught.has(i) else GOLD, g.caught.has(i), -1 if g.caught.has(i) else 2, true
		)
	if rally.active:
		for id in rally.poses:
			if id != multiplayer.get_unique_id() and net.names.has(id):
				var p = start + Vector2(clampf(-416 * rally.poses[id].z / g.distance, 0, 416), 0)
				draw_circle(p, 7, NIGHT)
				draw_circle(p, 5, Color(Critter.SCARVES[net.names.keys().find(id)]))
	draw_circle(start + Vector2(416 * t, 0), 8, SKY, true, -1, true)
	if rally.active and rally.elapsed < 0:
		if mobile:
			bottom -= 136
		card(Rect2(mid - 300, bottom - 174, 600, 120))
		text_at(
			"Waiting for crew" if rally.waiting else str(ceili(-rally.elapsed)),
			mid - 300,
			bottom - 125,
			34,
			GOLD,
			600
		)
		text_at(
			"Get every ring as a team. One squirrel must finish.", mid - 300, bottom - 91, 19, PAPER, 600
		)
		text_at(
			(
				"Left stick to run    •    Swipe to look    •    Tap Jump"
				if mobile
				else "Hold W + Shift     •     Mouse to steer     •     Space to jump"
			),
			mid - 300,
			bottom - 66,
			16,
			GOLD,
			600
		)
		return
	if not g.started and not rally.active:
		if mobile:
			bottom -= 136
		card(Rect2(mid - 337, bottom - 144, 674, 98))
		text_at(
			"Move to start    •    Gold under %d seconds" % Trial.MEDALS[g.index][0],
			mid - 337,
			bottom - 105,
			23,
			GOLD,
			674
		)
		text_at(
			(
				"Left stick to run    •    Swipe to look    •    Tap Jump"
				if mobile
				else (
					"WASD  Run     Mouse  Steer     Shift  Slide     Space  Jump     P  Pause"
					if web
					else "WASD  Run     Mouse  Steer     Shift  Slide     Space  Jump     Esc  Help"
				)
			),
			mid - 337,
			bottom - 69,
			18,
			PAPER,
			674
		)
		return
	var section = g.segment(d)
	var gap = section.lip - d
	var cue = ""
	if g.low_route:
		cue = "Lower limb    •    Keep sliding"
	elif g.fork_side and not rally.active:
		cue = "Lower limb on the " + ("left" if g.fork_side < 0 else "right")
	elif section.gap and gap > 0 and gap < maxf(16, g.speed * 0.86) and player.ground:
		var window = minf(maxf(4, g.speed * 0.44), maxf(5, g.speed * 0.80 - section.gap + 3))
		cue = ("Tap Jump" if mobile else "Space   •   Jump") if gap < window else "Gap ahead"
		if gap <= 3.5:
			cue = "Jump now!"
	elif g.speed < 14 and player.ground and not player.slide:
		cue = "Tap Slide" if mobile else "Hold Shift to slide"
	elif g.time < g.ring_flash:
		cue = "Ring boost!"
	elif g.time < g.pop_until:
		cue = "Perfect launch!"
	elif rush:
		cue = "Acorn rush!"
	if rally.active and count == g.rings.size() and not rally.finishers and not cue:
		cue = "All rings! Reach the finish"
	if cue:
		card(Rect2(mid - 150, bottom - 105, 300, 49))
		text_at(cue, mid - 150, bottom - 73, 21, GOLD, 300)
	var notice = g.banner if g.banner_end > g.time else ""
	if rally.active and rally.announce_until > rally.elapsed:
		notice = rally.announced
	if notice:
		card(Rect2(mid - 192, 99, 384, 44))
		text_at(notice, mid - 192, 128, 19, SKY if g.split_delta <= 0 else PAPER, 384)


func rally_results(host):
	var r = net.rally
	heading(net.game.outcome)
	label("%s    •    %s" % [net.game.mode, stamp(r.elapsed)], 92, 22)
	label(
		"%d/%d rings    •    %d finished" % [r.owners.size(), net.game.rings.size(), r.finishers.size()],
		133,
		20,
		GOLD
	)
	for i in net.names.size():
		var id = net.names.keys()[i]
		var title = "   •   Finish" if r.finishers.has(id) else ""
		label(
			"%s     •    Rings  %d%s" % [net.names[id], r.owners.values().count(id), title],
			183 + 26 * i,
			18
		)
	if host:
		button("Play again", 406, net.begin, GOLD)
		button("Back to lobby", 479, main.return_lobby, PRIMARY, 42, 356, 46)
	else:
		label("Waiting for the host", 451, 20)
	button("Leave game", 555, main.home, PAPER, 42, 356, 48)
