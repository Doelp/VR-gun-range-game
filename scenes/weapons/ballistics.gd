## Bullet flight: gravity plus drag proportional to speed squared. Pure
## functions, so drop and travel time are unit-tested.
class_name Ballistics
extends RefCounted

const GRAVITY := Vector3(0, -9.81, 0)


## One step. Returns [new_position, new_velocity].
static func step(position: Vector3, velocity: Vector3, drag: float, dt: float) -> Array:
	var accel := GRAVITY - velocity * velocity.length() * drag
	var next := velocity + accel * dt
	return [position + (velocity + next) * 0.5 * dt, next]


## Height and time when a bullet launched `angle` radians above level has
## travelled `distance` metres horizontally. {height, time}
static func at_distance(speed: float, drag: float, angle: float, distance: float) -> Dictionary:
	var p := Vector3.ZERO
	var v := Vector3(0, sin(angle), -cos(angle)) * speed
	var t := 0.0
	var dt := 0.002
	while t < 5.0:
		var s := step(p, v, drag, dt)
		var next: Vector3 = s[0]
		if -next.z >= distance:
			var f := (distance + p.z) / (p.z - next.z)
			return {"height": lerpf(p.y, next.y, f), "time": t + dt * f}
		p = next
		v = s[1]
		t += dt
	return {"height": p.y, "time": t}


## Launch angle that puts the bullet on a sight line `sight_height` above the
## muzzle at `distance` (the gun's zero).
static func zero_angle(speed: float, drag: float, distance: float, sight_height: float) -> float:
	var angle := 0.0
	for i in 4:
		var error: float = sight_height - at_distance(speed, drag, angle, distance).height
		angle += atan(error / distance)
	return angle
