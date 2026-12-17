extends SceneTree
const QA = preload("res://tests/rally.gd")
var games = []
var dt = 1.0 / 60


func _initialize():
	call_deferred("test")


func test():
	for i in 2:
		var branch = SubViewport.new()
		branch.own_world_3d = true
		root.add_child(branch)
		set_multiplayer(SceneMultiplayer.new(), branch.get_path())
		var scene = load("res://main.tscn").instantiate()
		branch.add_child(scene)
		games.append(scene)
		if i == 0:
			scene.net.host(false)
		else:
			scene.net.join_address("127.0.0.1")
	await create_timer(0.4).timeout
	var a = games[0]
	var b = games[1]
	assert(a.ui.screen == "lobby" and b.ui.screen == "lobby")
	a.ui.next_mode()
	a.net.begin()
	await create_timer(1).timeout
	assert(a.actors.size() == 1 and b.actors.size() == 1)
	assert(a.forest and b.forest and a.ui.screen == "run" and b.ui.screen == "run")
	var sky = a.weather.choice
	assert(sky >= 0 and b.weather.choice == sky)
	for step in 2200:
		for scene in games:
			var r = scene.net.rally
			var g = scene.net.game
			if not g.outcome:
				r.tick(dt)
				if r.elapsed >= 0 and not g.outcome:
					scene.race_step(g, QA.race_input(g), dt)
		if step % 6 == 0:
			await process_frame
		if a.net.game.outcome:
			break
	await create_timer(0.15).timeout
	print(a.ui.screen, " ", b.ui.screen, " ", a.net.game.outcome, " ", a.net.rally.owners)
	assert(a.ui.screen == "end" and b.ui.screen == "end" and a.net.game.outcome == "Crew victory!")
	a.net.begin()
	await create_timer(1).timeout
	assert(a.ui.screen == "run" and b.ui.screen == "run")
	assert(a.weather.choice == b.weather.choice and a.weather.choice != sky)
	b.home()
	await create_timer(0.23).timeout
	assert(a.net.names.size() == 1 and a.actors.size() == 0)
	a.return_lobby()
	assert(a.ui.screen == "lobby" and not a.forest)
	a.home()
	print("Two scenes, two network roots, live rally, scoreboards, rematch and exit passed")
	quit()
