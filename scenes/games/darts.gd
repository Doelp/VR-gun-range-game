## A dartboard with a tray of three darts and a scoreboard. The board faces
## local +Z; the throw line is on the floor at the regulation distance. After
## the third dart lands they return to the tray.
class_name Darts
extends Node3D

const HEIGHT := 1.73
const THROW_DISTANCE := 2.37
## Drawn a bit larger than regulation, which is kinder in VR.
const SCALE := 1.25
const RETURN_AFTER := 2.0

var rules := DartRules.new()
var darts: Array[Dart] = []

var _board: StaticBody3D
var _label: Label3D
var _thrown := {}


func _ready() -> void:
	_build_board()
	Decor.box(self, Vector3(1.2, 1.2, 0.03), Vector3(0, HEIGHT, 0.0), Decor.textured("walnut_veneer", 1.2,
		Color(0.55, 0.5, 0.45)), true)
	Decor.box(self, Vector3(1.0, 0.006, 0.05), Vector3(0, 0.012, THROW_DISTANCE), Decor.glowing(Color(1.0, 0.8, 0.2)))
	_label = Label3D.new()
	_label.position = Vector3(0.95, HEIGHT, 0.05)
	_label.font_size = 64
	_label.pixel_size = 0.0014
	_label.outline_size = 10
	add_child(_label)
	Decor.sign(self, "501 DARTS", Vector3(0, HEIGHT + 0.75, 0.03), 0.0, Vector2(0.8, 0.2))

	# the tray stands beside the throw line
	var tray := Vector3(0.8, 0.95, THROW_DISTANCE)
	var walnut := Decor.textured("walnut_veneer", 1.2)
	Decor.box(self, Vector3(0.3, 0.04, 0.3), tray, walnut, true)
	Decor.cylinder(self, 0.02, tray.y, Vector3(tray.x, tray.y / 2.0, tray.z), walnut)
	for i in 3:
		var dart := Dart.new()
		dart.name = "Dart%d" % i
		add_child(dart)
		dart.build_model(Color(0.8, 0.1, 0.08))
		dart.position = tray + Vector3((i - 1) * 0.07, 0.04, 0.0)
		dart.home = dart.global_transform
		dart.landed.connect(_on_landed)
		darts.append(dart)
	var button := ArcadeButton.new("NEW GAME")
	button.position = Vector3(0.95, HEIGHT - 0.55, 0.05)
	button.pressed.connect(reset)
	add_child(button)
	_refresh()


func reset() -> void:
	rules.reset()
	_thrown.clear()
	return_darts()
	_refresh()


func return_darts() -> void:
	for dart in darts:
		if not dart.is_picked_up():
			dart.go_home()


func _on_landed(dart: Dart, body: Node, point: Vector3) -> void:
	var points := 0
	if body == _board:
		var local := _board.to_local(point)
		points = DartRules.score(Vector2(local.x, local.y) / SCALE)
	if _thrown.size() >= 3:
		_thrown.clear()
	_thrown[dart] = true
	rules.add(points)
	_refresh()
	if _thrown.size() == 3:
		var tween := create_tween()
		tween.tween_interval(RETURN_AFTER)
		tween.tween_callback(return_darts)


func _refresh() -> void:
	var note := ""
	if rules.is_bust():
		note = "\nBUST"
	elif rules.remaining == 0:
		note = "\nGAME SHOT!"
	_label.text = "%d\nturn %d%s" % [rules.remaining, rules.turn, note]


## The face is built from the same radii and sectors the scoring uses.
func _build_board() -> void:
	_board = Decor.blocker(self, Vector3(0.56, 0.56, 0.06), Vector3(0, HEIGHT, 0.03))
	var radius := DartRules.DOUBLE_OUT * SCALE
	var disc := Decor.cylinder(_board, radius + 0.055, 0.05, Vector3(0, 0, -0.001),
		Decor.flat(Color(0.015, 0.015, 0.015), 0.9))
	disc.rotation.x = PI / 2

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var black := Color(0.03, 0.03, 0.03)
	var cream := Color(0.75, 0.68, 0.5)
	var red := Color(0.6, 0.03, 0.02)
	var green := Color(0.02, 0.3, 0.1)
	var bands := [[DartRules.OUTER_BULL, DartRules.TRIPLE_IN, false],
		[DartRules.TRIPLE_IN, DartRules.TRIPLE_OUT, true],
		[DartRules.TRIPLE_OUT, DartRules.DOUBLE_IN, false],
		[DartRules.DOUBLE_IN, DartRules.DOUBLE_OUT, true]]
	for i in 20:
		for band in bands:
			var color: Color = (red if i % 2 == 0 else green) if band[2] else (black if i % 2 == 0 else cream)
			var mid := TAU * i / 20.0
			_wedge(surface, band[0] * SCALE, band[1] * SCALE, mid - TAU / 40.0, mid + TAU / 40.0, color)
		var number := Label3D.new()
		number.text = str(DartRules.SECTORS[i])
		number.font_size = 48
		number.pixel_size = 0.0007
		number.position = Vector3(sin(TAU * i / 20.0), cos(TAU * i / 20.0), 0) * (radius + 0.028)
		number.position.z = 0.032
		_board.add_child(number)
	for i in 8:
		_wedge(surface, DartRules.BULL * SCALE, DartRules.OUTER_BULL * SCALE, TAU * i / 8.0, TAU * (i + 1) / 8.0, green)
		_wedge(surface, 0.0, DartRules.BULL * SCALE, TAU * i / 8.0, TAU * (i + 1) / 8.0, red)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.9
	surface.set_material(material)
	var face := MeshInstance3D.new()
	face.mesh = surface.commit()
	face.position.z = 0.031
	_board.add_child(face)


## Part of a ring between two clockwise-from-top angles.
func _wedge(surface: SurfaceTool, inner: float, outer: float, from: float, to: float, color: Color) -> void:
	var at := func(r: float, a: float) -> Vector3: return Vector3(sin(a) * r, cos(a) * r, 0)
	for vertex in [at.call(inner, from), at.call(outer, from), at.call(outer, to),
			at.call(inner, from), at.call(outer, to), at.call(inner, to)]:
		surface.set_color(color)
		surface.set_normal(Vector3.BACK)
		surface.add_vertex(vertex)
