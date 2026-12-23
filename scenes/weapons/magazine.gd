@tool
## A detachable magazine. Rounds are tracked here only while it is out of the
## gun; while seated, the gun's WeaponState owns the count.
class_name Magazine
extends XRToolsPickable

@export var capacity: int = 15
@export var rounds: int = 15:
	set(value):
		rounds = clampi(value, 0, capacity)
		_update_visuals()


func _ready() -> void:
	super()
	add_to_group("magazines")
	_update_visuals()


func _update_visuals() -> void:
	var top := get_node_or_null("TopRound") as Node3D
	if top:
		top.visible = rounds > 0
