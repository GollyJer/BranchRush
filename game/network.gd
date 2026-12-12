extends Node

# Both transports use the same host-owned simulation and RPCs.
const PORT = 27483
const Run = preload("res://game/run.gd")
const Trial = preload("res://game/trial.gd")
var rally = preload("res://game/rally.gd").new()
signal lobby_changed
signal disconnected(reason)
signal started
signal finished
signal message(text)
var steam
var lobby = 0
var opening = false
var names = {}
var nickname = "Hazel"
var mode = "Co-op"
var game
var course
var commands = {}
var generation = 0
var pending = []
var sequence = 0
var ack = {}
var last_input = {}
var frame = 0


func _ready():
	rally.name = "Rally"
	rally.net = self
	add_child(rally)
	multiplayer.connected_to_server.connect(func(): register.rpc_id(1, nickname))
	multiplayer.peer_disconnected.connect(on_leave)
	multiplayer.connection_failed.connect(func(): fail("Couldn’t connect to the host."))
	multiplayer.server_disconnected.connect(func(): fail("The host closed the yard."))
	if not Engine.has_singleton("Steam") or not ClassDB.class_exists("SteamMultiplayerPeer"):
		return
	var api = Engine.get_singleton("Steam")
	# Spacewar is the test App ID for local playtesting outside a Steam release.
	var app_id = int(OS.get_environment("SteamAppId"))
	var result = api.steamInitEx(app_id if app_id else 480, false)
	if result.get("status", -1) != 0:
		return
	steam = api
	steam.lobby_created.connect(created)
	steam.lobby_joined.connect(joined)
	steam.join_requested.connect(func(id, _friend): join_steam(id))
	nickname = steam.getPersonaName().left(16)
	var args = OS.get_cmdline_args()
	var index = args.find("+connect_lobby")
	if index >= 0 and args.size() > index + 1:
		join_steam.call_deferred(int(args[index + 1]))


func _process(_dt):
	if steam:
		steam.run_callbacks()


func stop():
	rally.clear()
	opening = false
	if lobby:
		steam.leaveLobby(lobby)
		lobby = 0
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	names.clear()
	game = null
	reset_inputs()


func fail(reason):
	stop()
	disconnected.emit(reason)


func host(use_steam):
	stop()
	if use_steam:
		opening = true
		steam.createLobby(1, 8)
		return
	var peer = ClassDB.instantiate("ENetMultiplayerPeer")
	if not peer or peer.create_server(PORT, 7) != OK:
		fail("Port %d is already in use." % PORT)
		return
	multiplayer.multiplayer_peer = peer
	names[1] = nickname
	lobby_changed.emit()


func join_address(address):
	stop()
	var peer = ClassDB.instantiate("ENetMultiplayerPeer")
	if not peer or peer.create_client(address, PORT) != OK:
		fail("Check the address and try again.")
		return
	multiplayer.multiplayer_peer = peer


func join_steam(id):
	stop()
	opening = true
	steam.joinLobby(id)


func created(result, id):
	if not opening:
		return
	if result != 1:
		fail("Steam couldn’t create a lobby.")
		return
	lobby = id
	var peer = ClassDB.instantiate("SteamMultiplayerPeer")
	if peer.host_with_lobby(id) != OK:
		fail("Steam couldn’t host the game.")
		return
	opening = false
	multiplayer.multiplayer_peer = peer
	names[1] = nickname
	lobby_changed.emit()


func joined(id, _permissions, _locked, response):
	if not opening:
		return
	if response != 1:
		fail("Steam couldn’t join this lobby.")
		return
	if steam.getLobbyOwner(id) == steam.getSteamID():
		return
	lobby = id
	opening = false
	var peer = ClassDB.instantiate("SteamMultiplayerPeer")
	if peer.connect_to_lobby(id) != OK:
		fail("Couldn’t connect to the Steam host.")
		return
	multiplayer.multiplayer_peer = peer


func on_leave(id):
	if not multiplayer.is_server() or not names.has(id):
		return
	names.erase(id)
	commands.erase(id)
	last_input.erase(id)
	ack.erase(id)
	if rally.active:
		rally.depart(id)
		remove_player.rpc(id)
		return
	if game:
		if game.outcome:
			return
		game.depart(id)
		remove_player.rpc(id)
		if game.outcome:
			end_run()
	else:
		update_lobby()


@rpc("authority", "reliable")
func remove_player(id):
	names.erase(id)
	if rally.active:
		rally.depart(id)
	elif game:
		game.depart(id)


@rpc("any_peer", "reliable")
func register(label: String):
	var id = multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or names.has(id):
		return
	if game or names.size() >= 8:
		multiplayer.multiplayer_peer.disconnect_peer(id)
		return
	var clean = label.strip_edges().replace("\n", " ").left(16)
	var base = clean if clean else "Squirrel"
	var alias = base
	var suffix = 2
	while names.values().has(alias):
		alias = "%s %d" % [base, suffix]
		suffix += 1
	names[id] = alias
	update_lobby()


func update_lobby():
	rally.clear()
	multiplayer.multiplayer_peer.refuse_new_connections = false
	if lobby:
		steam.setLobbyJoinable(lobby, true)
	sync_lobby.rpc(names, mode)
	lobby_changed.emit()


@rpc("authority", "reliable")
func sync_lobby(roster, kind):
	rally.clear()
	names = roster
	mode = kind
	game = null
	lobby_changed.emit()


func reset_inputs():
	commands.clear()
	pending.clear()
	ack.clear()
	last_input.clear()
	sequence = 0
	frame = 0


func begin():
	if not multiplayer.is_server():
		return
	if mode in rally.MODES and names.size() < 2:
		message.emit("A rally needs at least two squirrels")
		return
	if (mode == "Saboteur" and names.size() < 4) or (mode == "Tag" and names.size() < 2):
		message.emit("Need more players for " + mode)
		return
	if lobby:
		steam.setLobbyJoinable(lobby, false)
	reset_inputs()
	multiplayer.multiplayer_peer.refuse_new_connections = true
	generation += 1
	if mode in rally.MODES:
		game = Trial.new(rally.MODES.find(mode))
		begin_client.rpc(generation, names, mode, 0)
		rally.begin()
		return
	game = Run.new(course, names.keys(), mode)
	for id in names:
		if id != 1:
			begin_client.rpc_id(
				id, generation, names, mode, game.hunter if mode == "Tag" or game.hunter == id else 0
			)
	started.emit()


@rpc("authority", "reliable")
func begin_client(version, roster, kind, role):
	generation = version
	reset_inputs()
	names = roster
	mode = kind
	if mode in rally.MODES:
		game = Trial.new(rally.MODES.find(mode))
		rally.begin()
		return
	game = Run.new(course, names.keys(), mode)
	game.hunter = role
	started.emit()


func act(verb, target = 0):
	if multiplayer.is_server():
		host_action(1, verb, target)
	else:
		request.rpc_id(1, generation, verb, target)


func host_action(id, verb, target):
	if game.outcome:
		return
	game.action(id, verb, target)
	if game.outcome:
		end_run()


@rpc("any_peer", "reliable")
func request(version: int, verb: String, target):
	if target is not int and not (target is float and is_finite(target) and verb in ["throw", "pounce"]):
		return
	if game and not rally.active and multiplayer.is_server() and version == generation:
		host_action(multiplayer.get_remote_sender_id(), verb, target)


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func control(version: int, seq: int, wish: Vector3, slide: bool, jump: bool, hold: bool):
	var id = multiplayer.get_remote_sender_id()
	if (
		rally.active
		or not multiplayer.is_server()
		or not game
		or not game.players.has(id)
		or version != generation
	):
		return
	if not wish.is_finite() or seq <= ack.get(id, 0):
		return
	ack[id] = seq
	last_input[id] = game.time
	wish.y = 0
	commands[id] = {
		wish = wish.limit_length(1),
		slide = slide,
		jump = jump or commands.get(id, Run.EMPTY).jump,
		hold = hold
	}


func step(cmd, dt):
	if multiplayer.is_server():
		commands[1] = cmd
		for id in last_input:
			if game.time - last_input[id] > 0.35:
				commands.erase(id)
		game.tick(commands, dt)
		for input in commands.values():
			input.jump = false
		frame += 1
		if game.outcome:
			end_run()
		elif names.size() > 1 and frame % 3 == 0:
			send_state()
	else:
		sequence += 1
		control.rpc_id(1, generation, sequence, cmd.wish, cmd.slide, cmd.jump, cmd.hold)
		pending.append(cmd)
		if pending.size() > 45:
			pending.pop_front()
		game.time += dt
		predict(cmd, dt)


func predict(cmd, dt):
	var id = multiplayer.get_unique_id()
	var s = game.players[id]
	if s.out <= game.time:
		course.move(s, cmd.wish, cmd.slide, cmd.jump, game.hunter == id and cmd.hold, dt)


func send_state():
	var fruits = PackedByteArray()
	for i in game.fruit:
		fruits.append(int(game.fruit[i] > game.time))
	var states = {}
	for id in names:
		var s = game.players[id]
		states[id] = [
			s.pos, s.vel, s.face, s.ground, s.slide, s.glide, s.out, s.bag, s.climb, s.grace, s.buffer
		]
	for id in names:
		if id != 1:
			var me = game.players[id]
			snapshot.rpc_id(
				id,
				generation,
				ack.get(id, 0),
				states,
				fruits,
				game.loose,
				[
					game.time,
					game.stash,
					game.cat,
					game.traps,
					game.vote_time,
					game.bell_ready,
					game.notice,
					game.notice_until
				],
				[
					me.perks,
					me.points,
					me.cooldown,
					me.trap_ready,
					game.votes.get(id, 0),
					game.siphon_ready if id == game.hunter else 0.0
				]
			)


@rpc("authority", "call_remote", "unreliable_ordered", 2)
func snapshot(version, confirmed, states, fruits, loose, shared, personal):
	if not game or generation != version or game.outcome:
		return
	game.time = shared[0]
	game.stash = shared[1]
	game.cat = shared[2]
	game.traps = shared[3]
	game.vote_time = shared[4]
	game.bell_ready = shared[5]
	game.notice = shared[6]
	game.notice_until = shared[7]
	game.loose = loose
	for i in fruits.size():
		game.fruit[i] = INF if fruits[i] else 0.0
	for id in states:
		if not game.players.has(id):
			continue
		var s = game.players[id]
		var data = states[id]
		s.pos = data[0]
		s.vel = data[1]
		s.face = data[2]
		s.ground = data[3]
		s.slide = data[4]
		s.glide = data[5]
		s.out = data[6]
		s.bag = data[7]
		s.climb = data[8]
		s.grace = data[9]
		s.buffer = data[10]
	var me = game.players[multiplayer.get_unique_id()]
	me.perks = personal[0]
	me.points = personal[1]
	me.cooldown = personal[2]
	me.trap_ready = personal[3]
	game.votes[multiplayer.get_unique_id()] = personal[4]
	game.siphon_ready = personal[5]
	while pending.size() > sequence - confirmed:
		pending.pop_front()
	for cmd in pending:
		predict(cmd, 1.0 / 60)


func end_run():
	if names.size() > 1:
		var stats = {}
		for id in game.players:
			var s = game.players[id]
			stats[id] = [s.get("banked", 0), s.get("rescues", 0), s.get("knocks", 0)]
		results.rpc(generation, game.outcome, game.stash, game.time, game.hunter, stats)
	finished.emit()


@rpc("authority", "reliable")
func results(version, outcome, total, elapsed, hunter, stats):
	if game and version == generation:
		for id in stats:
			if game.players.has(id):
				game.players[id].banked = stats[id][0]
				game.players[id].rescues = stats[id][1]
				game.players[id].knocks = stats[id][2]
		game.outcome = outcome
		game.stash = total
		game.time = elapsed
		game.hunter = hunter
		finished.emit()
