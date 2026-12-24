## A target that stands up and falls when shot: steel plates that ring, pop-up
## silhouettes, and "don't shoot" targets. Built in code; its origin is the
## hinge at its foot and it faces +Z.
class_name PopTarget
extends StaticBody3D

signal knocked_down(target: PopTarget)

const DING := preload("res://assets/audio/steel_ding.wav")

var size := Vector2(0.3, 0.3)
var color := Color(0.85, 0.85, 0.82)
var round_plate := false
## Friendly: hitting it is a penalty.
var no_shoot := false
var points := 5
var up := true
var lit := false

var _face: MeshInstance3D

var _plate: Node3D


static func create(p_size: Vector2, p_color: Color, p_round := false) -> PopTarget:
	var t := PopTarget.new()
	t.size = p_size
	t.color = p_color
	t.round_plate = p_round
	return t


func _ready() -> void:
	collision_layer = 1
	_plate = Node3D.new()
	add_child(_plate)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.5
	mat.roughness = 0.5
	var mesh: PrimitiveMesh
	if round_plate:
		var c := CylinderMesh.new()
		c.top_radius = size.x / 2
		c.bottom_radius = size.x / 2
		c.height = 0.02
		mesh = c
	else:
		var b := BoxMesh.new()
		b.size = Vector3(size.x, size.y, 0.02)
		mesh = b
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = Vector3(0, size.y / 2, 0)
	if round_plate:
		mi.rotation.x = PI / 2
	_plate.add_child(mi)
	_face = mi
	var shape := BoxShape3D.new()
	shape.size = Vector3(size.x, size.y, 0.02)
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	cs.shape = shape
	cs.position = Vector3(0, size.y / 2, 0)
	add_child(cs)
	_apply(false)


func hit(info: Dictionary) -> int:
	if not up:
		return 0
	Effects.play_at(get_parent(), DING, info.position)
	set_up(false)
	knocked_down.emit(self)
	return -points if no_shoot else points


## Glow green: "shoot this one".
func set_lit(value: bool) -> void:
	lit = value
	if _face:
		_face.material_override = Decor.glowing(Color(0.15, 1.0, 0.25)) if value else null


func set_up(value: bool, animate := true) -> void:
	if up == value:
		return
	up = value
	_apply(animate)


func _apply(animate: bool) -> void:
	if _plate == null:
		return
	# a fallen target stops bullets no more
	(get_node("Shape") as CollisionShape3D).set_deferred("disabled", not up)
	var angle := 0.0 if up else -PI / 2
	if animate and is_inside_tree():
		create_tween().tween_property(_plate, "rotation:x", angle, 0.15)
	else:
		_plate.rotation.x = angle
