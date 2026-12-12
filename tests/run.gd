extends SceneTree


func _init():
	var course = load("res://game/course.gd").new()
	var s = course.rider(Vector3(0, 12, -6))
	for i in 78:
		course.move(s, Vector3.FORWARD, true, false, false, 1.0 / 60)
	assert(s.vel.length() > 14, "Sliding downhill should beat running speed")
	assert(s.pos.y < 8 and s.ground, "The rider should hug a descending branch")
	var game = load("res://game/run.gd").new(course, [1, 2], "Co-op")
	var first = game.players[1]
	first.pos = course.food[0]
	game.tick({}, 0.016)
	assert(first.bag.size() == 1)
	first.pos = course.HOME
	game.tick({}, 0.016)
	assert(first.bag.is_empty() and game.stash == 1 and first.points == 1)
	game.knock(2)
	assert(game.players[2].out == 0, "Spawn protection")
	game.time = 5
	game.knock(2)
	assert(game.players[2].out > game.time)
	first.bag.append(5)
	game.tick({}, 0.016)
	assert(game.players[2].out == 0 and game.stash == 4)
	game.upgrade(1, 0)
	assert(first.points == 1 and first.perks[0] == 1)
	var hidden = load("res://game/run.gd").new(course, [1, 2, 3, 4], "Saboteur")
	hidden.action(1, "bell")
	for id in [1, 2, 3]:
		hidden.action(id, "vote", hidden.hunter)
	assert(hidden.outcome == "Flying squirrel exposed!")
	var cat = load("res://game/run.gd").new(course, [1], "Cat chase")
	for i in 650:
		cat.tick({}, 1.0 / 60)
	assert(cat.players[1].out > cat.time, "The cat must be able to reach the central tree")
	var thrower = load("res://game/run.gd").new(course, [1], "Co-op")
	thrower.players[1].pos = course.food[0]
	thrower.tick({}, 0.016)
	thrower.players[1].face = Vector3.BACK
	thrower.action(1, "throw")
	for i in 60:
		thrower.tick({}, 1.0 / 60)
	assert(thrower.stash == 1, "A throw through the ring should score exactly once")
	var chase = load("res://game/run.gd").new(course, [1, 2, 3], "Tag")
	var crew = chase.players.keys().filter(func(id): return id != chase.hunter)
	chase.time = 6
	chase.knock(crew[0])
	chase.depart(crew[1])
	assert(chase.outcome == "Chaser caught the crew!")
	var chute = load("res://game/run.gd").new(course, [1], "Cat chase")
	chute.players[1].pos = course.paths[2].points[12]
	for i in 480:
		chute.tick({}, 1.0 / 60)
	assert(chute.players[1].out > chute.time, "The cat must follow through a chute")
	print("Gameplay checks passed")
	quit()
