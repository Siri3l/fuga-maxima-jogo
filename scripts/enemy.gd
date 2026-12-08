extends RefCounted

const Steering := preload("res://scripts/steering.gd")
const Level := preload("res://scripts/level.gd")
enum State { PATROL, WAIT, ALERT, CHASE, SEARCH, SCARED }
const LABELS := ["RONDA", "ESPERA", "ALERTA", "CAÇA", "BUSCA", "FUGA"]

var pos: Vector2
var vel := Vector2.ZERO
var facing: Vector2
var dog: bool
var state := State.PATROL
var route := PackedVector2Array()
var waypoint := 1
var clock := 0.0
var unseen := 0.0
var last_seen: Vector2
var scan_angle := 0.0


func _init(level: Level, cells: Array, is_dog: bool) -> void:
	dog = is_dog
	for cell: Vector2i in cells:
		route.append(level.center(cell))
	pos = route[0]
	facing = pos.direction_to(route[1])
	last_seen = pos


func change(next: State) -> void:
	state = next
	clock = 0.0
	unseen = 0.0
	scan_angle = facing.angle()


func sees(level: Level, player: Vector2, sneaking: bool) -> bool:
	if sneaking and level.hiding_at(player):
		return false
	var reach := (53.0 if dog else 66.0) * (0.55 if sneaking else 1.0)
	if pos.distance_squared_to(player) > reach * reach:
		return false
	if not dog and pos.direction_to(player).dot(facing) < 0.64:
		return false
	return level.clear_line(pos, player)


func tick(level: Level, player: Vector2, player_vel: Vector2,
		sneaking: bool, scared: bool, delta: float) -> void:
	clock += delta
	if scared and state != State.SCARED:
		change(State.SCARED)
	elif not scared and state == State.SCARED:
		change(State.PATROL)

	var visible := not scared and sees(level, player, sneaking)
	if visible:
		last_seen = player
		unseen = 0.0
	else:
		unseen += delta

	match state:
		State.PATROL, State.WAIT:
			if visible:
				change(State.ALERT)
			elif state == State.PATROL and pos.distance_to(route[waypoint]) < 2.0:
				change(State.WAIT)
			elif state == State.WAIT and clock >= 0.8:
				waypoint = (waypoint + 1) % route.size()
				facing = pos.direction_to(route[waypoint])
				change(State.PATROL)
		State.ALERT:
			if clock >= 0.42:
				change(State.CHASE if visible else State.SEARCH)
		State.CHASE:
			if unseen >= 0.65:
				change(State.SEARCH)
		State.SEARCH:
			if visible:
				change(State.CHASE)
			elif clock >= 2.6:
				change(State.PATROL)

	var speed := 38.0 if dog else 29.0
	var steer := -vel
	match state:
		State.PATROL:
			steer = navigate(level, route[waypoint], speed)
		State.ALERT:
			if pos.distance_squared_to(last_seen) > 0.01:
				facing = pos.direction_to(last_seen)
		State.CHASE:
			speed = 65.0 if dog else 57.0
			if not visible:
				steer = navigate(level, last_seen, speed)
			elif dog:
				steer = Steering.seek(pos, vel, speed, player)
			else:
				var lead := Steering.predict(pos, speed, player, player_vel)
				if level.clear_line(pos, lead, 3.0):
					steer = Steering.pursuit(pos, vel, speed, player, player_vel)
				else:
					steer = navigate(level, player, speed)
		State.SEARCH:
			steer = navigate(level, last_seen, speed)
			if pos.distance_to(last_seen) < 4.0:
				facing = Vector2.from_angle(scan_angle + sin(clock * 4.0) * 1.4)
		State.SCARED:
			speed = 61.0
			if dog:
				steer = Steering.flee(pos, vel, speed, player)
			else:
				steer = Steering.evade(pos, vel, speed, player, player_vel)
			steer = steer_around_wall(level, steer, speed, player)

	vel = (vel + (steer * 10.0).limit_length(480.0) * delta).limit_length(speed)
	var previous := pos
	pos = level.move(pos, vel, delta)
	vel = (pos - previous) / delta
	if vel.length_squared() > 9.0 and state != State.ALERT and state != State.WAIT:
		facing = vel.normalized()


func navigate(level: Level, target: Vector2, speed: float) -> Vector2:
	var next := level.next_target(pos, target)
	var slow_radius := 19.0 if next == target else 7.0
	return Steering.arrive(pos, vel, speed, next, slow_radius)


func steer_around_wall(level: Level, steer: Vector2, speed: float, threat: Vector2) -> Vector2:
	var heading := (steer + vel).normalized()
	if heading.is_zero_approx():
		heading = facing
	if level.clear_line(pos, pos + heading * 8.0, 3.0):
		return heading * speed - vel

	# Prioriza uma direção livre que aumente a distância até a ameaça.
	var best := Vector2.ZERO
	var best_score := -INF
	for angle in [-PI / 4, PI / 4, -PI / 2, PI / 2, PI]:
		var direction := heading.rotated(angle)
		var probe := pos + direction * 8.0
		var score := probe.distance_squared_to(threat)
		if score > best_score and level.clear_line(pos, probe, 3.0):
			best_score = score
			best = direction
	return best * speed - vel
