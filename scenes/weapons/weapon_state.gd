## Mechanical state of a magazine-fed, slide/bolt-action gun, with no nodes
## attached, so it can be unit-tested headlessly. Weapon (the pickable)
## drives this and turns its results into effects.
class_name WeaponState
extends RefCounted

const NO_MAGAZINE := -1

var data: WeaponData
## Rounds in the inserted magazine, or NO_MAGAZINE when the well is empty.
var magazine_rounds: int = NO_MAGAZINE
## A live round is in the chamber.
var chambered: bool = false
## The slide is held back by the slide stop (after the last shot).
var slide_locked: bool = false

var _cooldown_left: float = 0.0


func _init(p_data: WeaponData) -> void:
	data = p_data


func has_magazine() -> bool:
	return magazine_rounds != NO_MAGAZINE


## Seat a magazine holding `rounds`. Fails if one is already seated.
## Seating does not chamber a round: rack or release the slide for that.
func insert_magazine(rounds: int) -> bool:
	if has_magazine():
		return false
	magazine_rounds = clampi(rounds, 0, data.magazine_capacity)
	return true


## Drop the magazine. Returns the rounds left in it, or NO_MAGAZINE if none.
## A chambered round stays in the gun.
func eject_magazine() -> int:
	var rounds := magazine_rounds
	magazine_rounds = NO_MAGAZINE
	return rounds


## Pull the slide fully back and let it go. A chambered round is ejected
## (lost) and the next one is fed from the magazine. Returns true if a live
## round was ejected.
func rack() -> bool:
	var ejected_live := chambered
	chambered = false
	slide_locked = false
	_feed()
	return ejected_live


## Press the slide stop. Only does something when the slide is locked back.
func release_slide() -> void:
	if not slide_locked:
		return
	slide_locked = false
	_feed()


## Advance time for the fire-rate limit.
func tick(delta: float) -> void:
	_cooldown_left = maxf(0.0, _cooldown_left - delta)


func can_fire() -> bool:
	return chambered and _cooldown_left <= 0.0


## Trigger pull. Returns true if a shot was fired (false = dry fire or too
## soon). Firing cycles the action: it feeds the next round, or locks the
## slide back when the magazine is empty or missing.
func pull_trigger() -> bool:
	if not can_fire():
		return false
	chambered = false
	_cooldown_left = data.fire_interval
	_feed()
	if not chambered and data.slide_locks_on_empty:
		slide_locked = true
	return true


## Rounds in the gun: magazine plus chamber.
func total_rounds() -> int:
	return maxi(magazine_rounds, 0) + int(chambered)


func _feed() -> void:
	if magazine_rounds > 0:
		magazine_rounds -= 1
		chambered = true
