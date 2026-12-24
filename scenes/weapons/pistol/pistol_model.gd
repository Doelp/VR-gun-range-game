## The hand-made pistol's looks, built from the same parts as printed pistols.
extends Node3D


func _ready() -> void:
	GunParts.pistol(self, 0.19, 0.03, 0.04, _mat(Color(0.07, 0.07, 0.075), 0.1, 0.75),
		_mat(Color(0.16, 0.17, 0.19), 0.85, 0.32), _mat(Color(0.025, 0.025, 0.03), 0.6, 0.5))
	var accent := _mat(Color(0.9, 0.9, 0.85), 0.0, 0.4)
	GunParts.part(self, "FrontSight", [Vector2(-0.004, 0), Vector2(0.004, 0), Vector2(0.002, 0.009),
		Vector2(-0.002, 0.009)], 0.004, accent, Vector3(0, 0.075, -0.14), 0.001)
	for x in [-0.006, 0.006]:
		GunParts.part(self, "RearSight%d" % int(x > 0), [Vector2(-0.004, 0), Vector2(0.004, 0), Vector2(0.004, 0.009),
			Vector2(-0.004, 0.009)], 0.006, _mat(Color(0.03, 0.03, 0.03), 0.5, 0.5), Vector3(x, 0.075, 0.028), 0.001)


static func _mat(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	return m
