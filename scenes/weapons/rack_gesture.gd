## Turns how far back a hand has drawn a slide, charging handle, bolt or pump
## into one "racked" event. Pure logic.
class_name RackGesture
extends RefCounted

## Metres of travel that count as fully back.
var pull: float
var reached := false


func _init(p_pull := 0.035) -> void:
	pull = p_pull


## `travel` is metres drawn back from where the hand started. Returns true the
## moment a full stroke comes forward again.
func update(travel: float) -> bool:
	if travel >= pull:
		reached = true
	elif reached and travel <= pull * 0.35:
		reached = false
		return true
	return false


## The hand let go. Returns true if it had drawn the handle fully back.
func release() -> bool:
	var was := reached
	reached = false
	return was
