extends SceneTree

const Network = preload("res://game/network.gd")
const DT = 1.0 / 60
var peers = []


func _initialize():
	call_deferred("check_rally")


static func race_input(g):
	var s = g.players[1]
	var d = -s.pos.z
	var section = g.segment(d)
	var ahead = d + clampf(g.speed * 0.26, 3, 9)
	var target = g.center(ahead)
	if section.has("ring"):
		var ring = g.rings[section.ring]
		target.x += (ring.x - section.points.back().x) * smoothstep(20.0, 3.0, absf(ahead + ring.z))
	target -= s.pos
	target.y = 0
	return {
		wish = target.normalized(), slide = true, jump = section.gap and section.lip - d <= 2.5 and s.ground
	}


func check_rally():
	var course = preload("res://game/course.gd").new()
	for i in 2:
		var branch = Node.new()
		root.add_child(branch)
		set_multiplayer(SceneMultiplayer.new(), branch.get_path())
		var peer = Network.new()
		peer.name = "Network"
		peer.course = course
		branch.add_child(peer)
		peers.append(peer)
		if i == 0:
			peer.host(false)
		else:
			peer.join_address("127.0.0.1")
	await create_timer(0.45).timeout
	var host = peers[0]
	var guest = peers[1]
	assert(host.names.size() == 2)
	host.mode = host.rally.MODES[0]
	host.begin()
	await create_timer(0.2).timeout
	assert(host.rally.loaded.size() == 2 and guest.rally.active)
	host.rally.tick(DT)
	await create_timer(0.12).timeout
	assert(not guest.rally.waiting)
	for peer in peers:
		peer.rally.tick(3.1)
		peer.rally.tick(0.1)
	await create_timer(0.1).timeout
	assert(host.rally.poses.size() == 2)
	host.rally.validate(1, 0, Vector3.ZERO)
	assert(host.rally.owners.is_empty())
	# Two clients run the trail, sharing alternate rings. The host also
	# checks late and duplicate claims against the current round.
	for step in 2000:
		for peer in peers:
			var g = peer.game
			var count = g.caught.size()
			g.tick(race_input(g), DT)
			if g.caught.size() > count:
				var index = g.caught.keys().back()
				if peers[index % 2] == peer:
					peer.rally.collect(index)
			if g.outcome:
				g.outcome = ""
				peer.rally.collect(-1)
		if host.rally.finishers.size():
			break
	await create_timer(0.25).timeout
	assert(host.rally.owners.size() == 5)
	assert(host.rally.owners[1] == guest.multiplayer.get_unique_id())
	assert(guest.rally.owners == host.rally.owners)
	host.rally.tick(DT)
	await create_timer(0.12).timeout
	assert(guest.game.outcome == "Crew victory!" and host.game.outcome == guest.game.outcome)
	var previous = host.generation
	host.begin()
	await create_timer(0.2).timeout
	assert(guest.rally.owners.is_empty() and guest.game.outcome.is_empty())
	guest.rally.bank(previous, 1, 0)
	assert(not guest.game.caught.has(0))
	guest.game.caught[0] = true
	guest.game.caught[1] = true
	guest.rally.regroup()
	assert(guest.game.players[1].pos == guest.game.checkpoints[3])
	assert(guest.game.caught.size() == 2 and guest.game.falls == 0)
	host.rally.tick(DT)
	host.rally.tick(94)
	await create_timer(0.12).timeout
	assert(guest.game.outcome == "Time’s up!")
	host.game = null
	host.mode = "Co-op"
	host.update_lobby()
	await create_timer(0.12).timeout
	assert(not guest.rally.active and not guest.game)
	host.begin()
	await create_timer(0.12).timeout
	assert(guest.game.mode == "Co-op")
	guest.stop()
	host.stop()
	print("Ring rally, shared captures, replay, timeout and backyard switch passed")
	quit()
