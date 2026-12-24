## Shaped gun parts: side profiles extruded across the gun's width with
## bevelled edges, plus the details that make them read as a firearm. Profiles
## are points in (z, y): -z toward the muzzle, +y up.
class_name GunParts
extends RefCounted


## A mesh from a side profile, `width` across x, with chamfered edges.
static func extrude(profile: PackedVector2Array, width: float, bevel: float, material: Material) -> ArrayMesh:
	var points := profile.duplicate()
	if Geometry2D.is_polygon_clockwise(points):
		points.reverse()
	bevel = minf(bevel, width * 0.4)
	var count := points.size()
	# the flat sides are pulled in from the outline by the bevel
	var inset := PackedVector2Array()
	for i in count:
		var before := (points[i] - points[(i + count - 1) % count]).normalized()
		var after := (points[(i + 1) % count] - points[i]).normalized()
		var n1 := Vector2(-before.y, before.x) # inward for a counter-clockwise outline
		var n2 := Vector2(-after.y, after.x)
		var miter := (n1 + n2) / maxf(1.0 + n1.dot(n2), 0.35)
		inset.append(points[i] + miter * bevel)
	var triangles := Geometry2D.triangulate_polygon(inset)
	if triangles.is_empty(): # too thin to inset
		inset = points
		triangles = Geometry2D.triangulate_polygon(points)

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := width / 2.0
	var at := func(p: Vector2, x: float) -> Vector3: return Vector3(x, p.y, p.x)
	for side in [-1.0, 1.0]:
		for t in range(0, triangles.size(), 3):
			_triangle(surface, at.call(inset[triangles[t]], side * half), at.call(inset[triangles[t + 1]], side * half),
				at.call(inset[triangles[t + 2]], side * half), Vector3(side, 0, 0))
	for i in count:
		var j := (i + 1) % count
		var edge := (points[j] - points[i]).normalized()
		var out := Vector3(0, -edge.x, edge.y)
		_quad(surface, at.call(points[i], -(half - bevel)), at.call(points[j], -(half - bevel)),
			at.call(points[j], half - bevel), at.call(points[i], half - bevel), out)
		for side in [-1.0, 1.0]:
			_quad(surface, at.call(points[i], side * (half - bevel)), at.call(points[j], side * (half - bevel)),
				at.call(inset[j], side * half), at.call(inset[i], side * half), out + Vector3(side, 0, 0))
	surface.set_material(material)
	return surface.commit()


static func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3) -> void:
	_triangle(surface, a, b, c, out)
	_triangle(surface, a, c, d, out)


static func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, out: Vector3) -> void:
	var normal := (b - a).cross(c - a)
	if normal.length_squared() < 1e-14:
		return
	normal = normal.normalized()
	if normal.dot(out) > 0.0: # Godot's front faces wind clockwise
		var swap := b
		b = c
		c = swap
		normal = -normal
	for vertex in [a, b, c]:
		surface.set_normal(-normal)
		surface.add_vertex(vertex)


static func part(parent: Node, n: String, profile: Array, width: float, material: Material,
		pos := Vector3.ZERO, bevel := 0.004) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = extrude(PackedVector2Array(profile), width, bevel, material)
	mi.position = pos
	parent.add_child(mi)
	return mi


## A pistol slide centred on its own origin, so it can be drawn back: chamfered
## nose, rear serrations and an ejection port.
static func slide(parent: Node, pos: Vector3, length: float, width: float, material: Material,
		dark: Material) -> MeshInstance3D:
	var h := length / 2.0
	var node := part(parent, "Slide", [Vector2(-h, -0.013), Vector2(-h, 0.006), Vector2(-h + 0.012, 0.015),
		Vector2(h - 0.004, 0.015), Vector2(h, 0.01), Vector2(h, -0.013)], width, material, pos, 0.005)
	for i in 6:
		for side in [-1.0, 1.0]:
			var cut := part(node, "Serration%d" % (i * 2 + int(side > 0)), [Vector2(-0.0015, -0.01),
				Vector2(0.0025, 0.011), Vector2(0.005, 0.011), Vector2(0.001, -0.01)], 0.0012, dark,
				Vector3(side * width / 2.0, 0, h - 0.04 + i * 0.006), 0.0003)
			cut.rotation.y = 0.0
	part(node, "EjectionPort", [Vector2(-0.022, -0.004), Vector2(-0.022, 0.012), Vector2(0.018, 0.012),
		Vector2(0.018, -0.004)], 0.0015, dark, Vector3(width / 2.0, 0, -0.005), 0.0004)
	return node


## The raked grip with a beavertail, finger shape and checkered panels.
static func grip(parent: Node, width: float, material: Material, dark: Material) -> MeshInstance3D:
	var node := part(parent, "Grip", [Vector2(-0.02, 0.032), Vector2(-0.018, 0.005), Vector2(-0.026, -0.02),
		Vector2(-0.026, -0.03), Vector2(-0.018, -0.083), Vector2(-0.02, -0.092), Vector2(0.036, -0.092),
		Vector2(0.033, -0.075), Vector2(0.024, -0.03), Vector2(0.023, 0.0), Vector2(0.028, 0.018),
		Vector2(0.044, 0.03), Vector2(0.042, 0.036), Vector2(0.0, 0.036)], width, material, Vector3.ZERO, 0.007)
	for i in 7:
		for side in [-1.0, 1.0]:
			var y := -0.02 - i * 0.008
			var z := 0.003 + i * 0.0012
			part(node, "Checker%d" % (i * 2 + int(side > 0)), [Vector2(z - 0.014, y), Vector2(z - 0.014, y - 0.0035),
				Vector2(z + 0.014, y - 0.0035), Vector2(z + 0.014, y)], 0.001, dark, Vector3(side * width / 2.0, 0, 0), 0.0003)
	return node


## The trigger and the loop around it.
static func trigger(parent: Node, material: Material, guard: Material) -> void:
	part(parent, "Trigger", [Vector2(-0.033, 0.024), Vector2(-0.028, 0.024), Vector2(-0.029, 0.012),
		Vector2(-0.036, 0.001), Vector2(-0.039, 0.003), Vector2(-0.034, 0.012)], 0.006, material, Vector3.ZERO, 0.0012)
	part(parent, "TriggerGuard", [Vector2(-0.058, 0.026), Vector2(-0.062, -0.002), Vector2(-0.05, -0.012),
		Vector2(-0.02, -0.012), Vector2(-0.018, -0.006), Vector2(-0.048, -0.006), Vector2(-0.055, 0.001),
		Vector2(-0.052, 0.026)], 0.009, guard, Vector3.ZERO, 0.0015)


## A whole pistol. The slide is named "Slide", as Weapon expects.
static func pistol(model: Node3D, length: float, width: float, rear_z: float, body: Material,
		top: Material, dark: Material) -> void:
	var front := rear_z - length
	part(model, "Frame", [Vector2(rear_z - 0.004, 0.047), Vector2(front + 0.008, 0.047), Vector2(front + 0.008, 0.033),
		Vector2(front + 0.02, 0.022), Vector2(-0.055, 0.02), Vector2(-0.02, 0.022), Vector2(rear_z - 0.004, 0.03)],
		width * 0.9, body, Vector3.ZERO, 0.004)
	# the accessory rail under the dust cover
	for i in 3:
		part(model, "Rail%d" % i, [Vector2(0, 0), Vector2(0.008, 0), Vector2(0.008, -0.004), Vector2(0, -0.004)],
			width * 0.7, body, Vector3(0, 0.023, front + 0.025 + i * 0.014), 0.001)
	slide(model, Vector3(0, 0.06, rear_z - length / 2.0), length, width, top, dark)
	grip(model, width * 0.98, body, dark)
	trigger(model, dark, body)
