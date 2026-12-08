extends RefCounted
## Funções puras. Cada comportamento devolve a diferença de velocidade desejada.

static func seek(pos: Vector2, vel: Vector2, speed: float, target: Vector2) -> Vector2:
	return pos.direction_to(target) * speed - vel


static func flee(pos: Vector2, vel: Vector2, speed: float, threat: Vector2) -> Vector2:
	return threat.direction_to(pos) * speed - vel


static func arrive(pos: Vector2, vel: Vector2, speed: float, target: Vector2, radius: float) -> Vector2:
	var scale_factor := minf(pos.distance_to(target) / radius, 1.0)
	return seek(pos, vel, speed * scale_factor, target)


static func predict(pos: Vector2, speed: float, target: Vector2, target_vel: Vector2) -> Vector2:
	var horizon := minf(pos.distance_to(target) / maxf(speed, 1.0), 0.65)
	return target + target_vel * horizon


static func pursuit(pos: Vector2, vel: Vector2, speed: float, target: Vector2, target_vel: Vector2) -> Vector2:
	return seek(pos, vel, speed, predict(pos, speed, target, target_vel))


static func evade(pos: Vector2, vel: Vector2, speed: float, threat: Vector2, threat_vel: Vector2) -> Vector2:
	return flee(pos, vel, speed, predict(pos, speed, threat, threat_vel))
