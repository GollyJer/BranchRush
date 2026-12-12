extends SceneTree

# Four separate multiplayer roots exercise real ENet serialization on loopback.
const Network = preload("res://game/network.gd")
var peers = []
var finished_count = 0
var started_count = 0


func _initialize():
	call_deferred("check_session")


func check_session():
	var map = preload("res://game/course.gd").new()
	for i in 4:
		var branch = Node.new()
		root.add_child(branch)
		set_multiplayer(SceneMultiplayer.new(), branch.get_path())
		var peer = Network.new()
		peer.name = "Network"
		peer.course = map
		peer.nickname = "Scout"
		peer.started.connect(func(): started_count += 1)
		peer.finished.connect(func(): finished_count += 1)
		branch.add_child(peer)
		peers.append(peer)
		if i == 0:
			peer.host(false)
		else:
			peer.join_address("127.0.0.1")
	await create_timer(0.45).timeout
	var host = peers[0]
	assert(host.names.size() == 4)
	host.mode = "Saboteur"
	host.begin()
	await create_timer(0.25).timeout
	assert(started_count == 4)
	var culprit = host.game.hunter
	var scout = host.names.keys().filter(func(id): return id != culprit)[0]
	host.game.deposit(scout, 5)
	host.game.deposit(culprit, 1)
	assert(host.game.stash == 2)
	for client in peers.slice(1):
		var own_role = culprit if client.multiplayer.get_unique_id() == culprit else 0
		assert(client.game.hunter == own_role)
	host.act("bell")
	host.send_state()
	await create_timer(0.2).timeout
	for client in peers.slice(1):
		assert(client.game.vote_time > 0)
		assert((client.game.siphon_ready > 0) == (client.multiplayer.get_unique_id() == culprit))
		client.act("vote", culprit)
	await create_timer(0.2).timeout
	assert(finished_count == 4)
	for peer in peers:
		assert(peer.game.outcome == "Flying squirrel exposed!")
		assert(peer.game.players[scout].banked == 3 and not peer.game.players[culprit].banked)
	for client in peers.slice(1):
		client.stop()
		await create_timer(0.08).timeout
	assert(host.names.size() == 1 and finished_count == 4)
	host.stop()
	print("Four-player session passed")
	quit()
