## A magnified picture on the back of a scope: a camera at the objective end
## renders into the eyepiece disc, only while the gun is held.
class_name ScopeView
extends Node3D

const SHADER := """
shader_type spatial;
render_mode unshaded;
uniform sampler2D view : source_color, filter_linear;
void fragment() {
	vec2 d = UV - vec2(0.5);
	float r = length(d);
	if (r > 0.5) discard;
	vec3 c = texture(view, UV).rgb;
	float line = step(min(abs(d.x), abs(d.y)), 0.003) * step(0.03, max(abs(d.x), abs(d.y)));
	float dot_mark = step(r, 0.006);
	// range ticks under the centre for holding over
	float tick = step(abs(d.x), 0.03) * step(abs(mod(d.y + 0.035, 0.07) - 0.035), 0.003) * step(0.04, d.y);
	c = mix(c, vec3(0.0), max(line, tick));
	c = mix(c, vec3(1.0, 0.1, 0.05), dot_mark);
	c *= 1.0 - smoothstep(0.42, 0.5, r);
	ALBEDO = c;
}
"""

@export var magnification := 4.0
## Front of the scope, relative to this node (which sits at the eyepiece).
@export var objective_offset := Vector3(0, 0, -0.26)

var _viewport: SubViewport
var _camera: Camera3D


func _ready() -> void:
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(384, 384)
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	_camera = Camera3D.new()
	_camera.fov = 2.0 * rad_to_deg(atan(tan(deg_to_rad(30.0)) / magnification))
	_camera.far = 500.0
	_viewport.add_child(_camera)
	_camera.current = true
	var quad := QuadMesh.new()
	quad.size = Vector2(0.036, 0.036)
	var shader := Shader.new()
	shader.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("view", _viewport.get_texture())
	quad.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	add_child(mi)


func _process(_delta: float) -> void:
	var gun := _weapon()
	var held := gun != null and gun.is_picked_up()
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if held else SubViewport.UPDATE_DISABLED
	if held:
		_camera.global_transform = Transform3D(global_basis.orthonormalized(), to_global(objective_offset))


func _weapon() -> Weapon:
	var node := get_parent()
	while node and not node is Weapon:
		node = node.get_parent()
	return node as Weapon
