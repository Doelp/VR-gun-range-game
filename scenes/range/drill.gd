## Timing and rules for the range's timed drills, with no nodes, so it can be
## unit-tested. The director raises targets and reports hits.
class_name Drill
extends RefCounted

enum Kind { PLATES, POPUP, HOUSE, REACTION, MOVERS, SCORE }
enum State { IDLE, STANDBY, RUNNING, DONE }

const NAMES := ["Plate rack", "Pop-ups", "Shoot house", "Reaction", "Moving targets", "Score attack"]
const REACTION_ROUNDS := 8
const WRONG_PENALTY := 0.25
const MOVERS_TIME := 30.0
const SCORE_TIME := 45.0
const POPUP_ROUNDS := 10
const POPUP_UP_TIME := 1.6
const NO_SHOOT_PENALTY := 5.0
const TIME_LIMIT := 90.0

var kind: Kind = Kind.PLATES
var state: State = State.IDLE
var elapsed := 0.0
var targets_left := 0
var hits := 0
var misses := 0
var penalties := 0
var rounds_left := 0
var split_times: Array[float] = []
## Points, for the drills where more is better.
var score := 0

var _standby_left := 0.0
var _up_left := 0.0
var _gap := 0.0
var _lit := false
var _lit_time := 0.0


## `delay` is the random wait before the buzzer.
func start(p_kind: Kind, target_count: int, delay: float) -> void:
	kind = p_kind
	state = State.STANDBY
	elapsed = 0.0
	targets_left = target_count
	rounds_left = POPUP_ROUNDS
	hits = 0
	misses = 0
	penalties = 0
	split_times.clear()
	score = 0
	_lit = false
	_gap = 1.0
	if kind == Kind.REACTION:
		rounds_left = REACTION_ROUNDS
	_standby_left = delay
	_up_left = 0.0


func stop() -> void:
	state = State.IDLE


## Advance time. Returns what the director should do now: "go" (buzzer),
## "raise" (pop up a target), "drop" (it got away), "light" (light one up),
## "done", or "".
func tick(delta: float) -> String:
	if state == State.STANDBY:
		_standby_left -= delta
		if _standby_left <= 0.0:
			state = State.RUNNING
			return "go"
		return ""
	if state != State.RUNNING:
		return ""
	elapsed += delta
	if (kind == Kind.MOVERS and elapsed >= MOVERS_TIME) or (kind == Kind.SCORE and elapsed >= SCORE_TIME):
		state = State.DONE
		return "done"
	if kind == Kind.REACTION:
		if _lit:
			_lit_time += delta
		else:
			_gap -= delta
			if _gap <= 0.0:
				_lit = true
				_lit_time = 0.0
				return "light"
	if elapsed >= TIME_LIMIT:
		state = State.DONE
		return "done"
	if kind != Kind.POPUP:
		return ""
	if _up_left > 0.0:
		_up_left -= delta
		if _up_left <= 0.0:
			misses += 1
			return "drop" if rounds_left > 0 else _finish()
		return ""
	rounds_left -= 1
	_up_left = POPUP_UP_TIME
	return "raise"


## Higher is better (points) rather than lower (seconds).
static func is_points(k: Kind) -> bool:
	return k == Kind.MOVERS or k == Kind.SCORE


## Points scored in a drill that counts them.
func add_points(points: int) -> void:
	if state == State.RUNNING and is_points(kind):
		score += maxi(points, 0)


## The reaction drill's target was hit: the lit one, or a wrong one. `gap` is
## the wait before the next lights.
func reaction_hit(lit: bool, gap := 1.0) -> String:
	if state != State.RUNNING or kind != Kind.REACTION:
		return ""
	if not lit or not _lit:
		penalties += 1
		return ""
	_lit = false
	_gap = gap
	split_times.append(_lit_time)
	hits += 1
	rounds_left -= 1
	return _finish() if rounds_left <= 0 else ""


## Average seconds from a light to its hit, plus penalties.
func reaction_time() -> float:
	var mean := 0.0
	for t in split_times:
		mean += t / split_times.size()
	return mean + penalties * WRONG_PENALTY


## What goes on the best-score board.
func result() -> float:
	if is_points(kind):
		return score
	return reaction_time() if kind == Kind.REACTION else score_time()


## A target fell. Returns "done" when that ends the drill.
func target_down(no_shoot: bool) -> String:
	if state != State.RUNNING:
		return ""
	if no_shoot:
		penalties += 1
		return ""
	hits += 1
	split_times.append(POPUP_UP_TIME - _up_left if kind == Kind.POPUP else elapsed)
	if kind == Kind.POPUP:
		_up_left = 0.0
		return _finish() if rounds_left <= 0 else ""
	targets_left -= 1
	return _finish() if targets_left <= 0 else ""


## Seconds including penalties (lower is better).
func score_time() -> float:
	return elapsed + penalties * NO_SHOOT_PENALTY


func summary() -> String:
	match state:
		State.STANDBY:
			return "%s: stand by..." % NAMES[kind]
		State.RUNNING:
			if is_points(kind):
				var length := MOVERS_TIME if kind == Kind.MOVERS else SCORE_TIME
				return "%s: %d points, %.0f s left" % [NAMES[kind], score, ceilf(length - elapsed)]
			if kind == Kind.REACTION:
				return "Reaction: %d to go" % rounds_left
			return "%s: %.1f s" % [NAMES[kind], elapsed]
		State.DONE:
			if is_points(kind):
				return "%s: %d points" % [NAMES[kind], score]
			if kind == Kind.REACTION:
				if rounds_left > 0:
					return "Reaction: time up, %d left" % rounds_left
				return "Reaction: %.2f s average (%d wrong)" % [reaction_time(), penalties]
			if kind == Kind.POPUP:
				var mean := 0.0
				for t in split_times:
					mean += t / split_times.size()
				return "Pop-ups: %d/%d hit, average reaction %.2f s" % [hits, POPUP_ROUNDS, mean]
			if targets_left > 0:
				return "%s: time up, %d left" % [NAMES[kind], targets_left]
			var extra := "" if penalties == 0 else " (incl. %d penalties)" % penalties
			return "%s: %.2f s%s" % [NAMES[kind], score_time(), extra]
	return "Free shooting"


func _finish() -> String:
	state = State.DONE
	return "done"
