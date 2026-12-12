extends Node

# Each squirrel runs the local trial for responsive jumping. Only the host
# grants rings, owns the shared countdown and decides when the crew is done.
const MODES = ["Rally · Sunbreak", "Rally · Foxglove", "Rally · Stormcrow"]
const DURATION = 90.0
const COUNTDOWN = 3.0
var net
var active = false
var elapsed = -COUNTDOWN
var waiting = false
var loaded = {}
var poses = {}
var owners = {}
var finishers = {}
var clock = 0.0
var announced = ""
var announce_until = 0.0


func clear():
	active = false
	loaded.clear()
	poses.clear()
	owners.clear()
	finishers.clear()


func begin():
	clear()
	active = true
	elapsed = -COUNTDOWN
	waiting = true
	clock = 0
	announced = ""
	announce_until = 0
	net.started.emit()
	if multiplayer.is_server():
		loaded[1] = true
	else:
		ready_to_play.rpc_id(1, net.generation)


func current(version):
	return active and version == net.generation and net.game != null and not net.game.outcome


@rpc("any_peer", "reliable")
func ready_to_play(version: int):
	var id = multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and current(version) and net.names.has(id):
		loaded[id] = true


func depart(id):
	poses.erase(id)
	loaded.erase(id)
	# The crew keeps rings and finishes already banked by a departing player.


func tick(dt):
	var server = multiplayer.is_server()
	clock += dt
	if waiting:
		if not server or (loaded.size() < net.names.size() and clock < 10):
			return
		waiting = false
		clock = 0
		go.rpc(net.generation)
	elapsed += dt
	if server:
		if owners.size() == net.game.rings.size() and not finishers.is_empty():
			end.rpc(net.generation, true, elapsed)
			return
		if elapsed >= DURATION:
			end.rpc(net.generation, false, DURATION)
			return
	if clock < 0.05:
		return
	clock = 0
	var s = net.game.players[1]
	if server:
		poses[1] = s.pos
		sync.rpc(net.generation, elapsed, poses)
	else:
		report.rpc_id(1, net.generation, s.pos)


@rpc("authority", "reliable")
func go(version: int):
	if current(version):
		waiting = false
		elapsed = -COUNTDOWN


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func report(version: int, pos: Vector3):
	var id = multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or not current(version) or not net.names.has(id):
		return
	if pos.is_finite() and pos.length_squared() < 2000000:
		poses[id] = pos


@rpc("authority", "call_remote", "unreliable_ordered", 2)
func sync(version: int, seconds: float, positions: Dictionary):
	if current(version) and not waiting:
		elapsed = maxf(elapsed, seconds)
		poses = positions


func collect(index):
	var pos = net.game.players[1].pos
	if multiplayer.is_server():
		validate(1, index, pos)
	else:
		claim.rpc_id(1, net.generation, index, pos)


@rpc("any_peer", "reliable")
func claim(version: int, index: int, pos: Vector3):
	if multiplayer.is_server() and current(version):
		validate(multiplayer.get_remote_sender_id(), index, pos)


func validate(id, index, pos):
	var g = net.game
	if waiting or elapsed < 0 or not net.names.has(id) or not pos.is_finite():
		return
	if index == -1:
		if -pos.z < g.distance or finishers.has(id):
			return
	elif index < 0 or index >= g.rings.size() or owners.has(index):
		return
	elif (pos + Vector3.UP * 1.1).distance_to(g.rings[index]) > g.RING_RADIUS + 1.0:
		return
	bank.rpc(net.generation, id, index)


@rpc("authority", "call_local", "reliable")
func bank(version: int, id: int, index: int):
	if not current(version):
		return
	var who = net.names.get(id, "Crew")
	if index == -1:
		finishers[id] = true
		announced = who + " reached the finish!"
	else:
		owners[index] = id
		net.game.caught[index] = true
		announced = "%s got ring %d!" % [who, index + 1]
	announce_until = elapsed + 1.3


@rpc("authority", "call_local", "reliable")
func end(version: int, won: bool, seconds: float):
	if current(version):
		elapsed = seconds
		net.game.outcome = "Crew victory!" if won else "Time’s up!"
		net.finished.emit()


func regroup():
	# On a finish, send this runner back to the first ring still needed.
	var g = net.game
	for i in g.sections.size():
		var section = g.sections[i]
		if section.has("ring") and not g.caught.has(section.ring):
			g.checkpoint = i
			g.respawn(false)
			g.banner = "Find ring %d" % (section.ring + 1)
			g.banner_end = g.time + 1.6
			return
