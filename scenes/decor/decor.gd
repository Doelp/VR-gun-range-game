## Shared building blocks for the scenery: textured materials, boxes, imported
## models and wall signs. Textures and models are CC0 (assets/polyhaven).
class_name Decor
extends RefCounted

const TEXTURES := "res://assets/polyhaven/textures/%s/%s.jpg"
const MODELS := "res://assets/polyhaven/models/%s/%s.gltf"

static var _materials := {}


## A texture tiled every `tile` metres in world space, so any box of any size
## looks right. Only for things that don't move.
static func textured(texture: String, tile := 2.0, tint := Color.WHITE) -> StandardMaterial3D:
	var key := "%s %s %s" % [texture, tile, tint]
	if not _materials.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = tint
		mat.albedo_texture = load(TEXTURES % [texture, "diff"])
		mat.normal_enabled = true
		mat.normal_texture = load(TEXTURES % [texture, "nor"])
		mat.roughness_texture = load(TEXTURES % [texture, "rough"])
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3.ONE / tile
		_materials[key] = mat
	return _materials[key]


static func flat(color: Color, roughness := 0.8, metallic := 0.0) -> StandardMaterial3D:
	var key := "%s %s %s" % [color, roughness, metallic]
	if not _materials.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = roughness
		mat.metallic = metallic
		_materials[key] = mat
	return _materials[key]


## Something that looks lit from within (screens, tubes, lamp shades).
static func glowing(color: Color) -> StandardMaterial3D:
	var key := "glow %s" % color
	if not _materials.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_materials[key] = mat
	return _materials[key]


## A box; with `solid` it is static world, so it blocks players and bullets.
static func box(parent: Node, size: Vector3, pos: Vector3, material: Material, solid := false) -> Node3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var node: Node3D = mi
	if solid:
		node = blocker(parent, size, Vector3.ZERO)
		node.add_child(mi)
	else:
		parent.add_child(mi)
	node.position = pos
	return node


## An invisible static box, for giving models something to bump into.
static func blocker(parent: Node, size: Vector3, pos: Vector3) -> StaticBody3D:
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	var body := StaticBody3D.new()
	body.position = pos
	body.add_child(cs)
	parent.add_child(body)
	return body


static func cylinder(parent: Node, radius: float, height: float, pos: Vector3, material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	mesh.rings = 0
	mesh.material = material
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


## A Poly Haven model. They stand on their origin and face +Z.
static func model(parent: Node, name: String, pos: Vector3, yaw := 0.0, scale := 1.0) -> Node3D:
	var node: Node3D = (load(MODELS % [name, name]) as PackedScene).instantiate()
	node.position = pos
	node.rotation.y = yaw
	node.scale = Vector3.ONE * scale
	parent.add_child(node)
	return node


## A framed sign or poster facing +Z turned by `yaw`.
static func sign(parent: Node, text: String, pos: Vector3, yaw: float, size: Vector2,
		back := Color(0.08, 0.09, 0.1), ink := Color(0.93, 0.9, 0.82)) -> Node3D:
	var node := Node3D.new()
	node.position = pos
	node.rotation.y = yaw
	parent.add_child(node)
	box(node, Vector3(size.x + 0.05, size.y + 0.05, 0.02), Vector3.ZERO, flat(Color(0.03, 0.03, 0.03), 0.4))
	box(node, Vector3(size.x, size.y, 0.004), Vector3(0, 0, 0.012), flat(back, 0.9))
	var label := Label3D.new()
	label.text = text
	label.font_size = 64
	label.modulate = ink
	label.outline_size = 0
	label.position.z = 0.017
	# fit the longest line and the line count inside the frame
	var lines := text.split("\n")
	var longest := 1
	for line in lines:
		longest = maxi(longest, line.length())
	label.pixel_size = minf(size.x * 0.9 / (longest * 36.0), size.y * 0.85 / (lines.size() * 92.0))
	node.add_child(label)
	return node
