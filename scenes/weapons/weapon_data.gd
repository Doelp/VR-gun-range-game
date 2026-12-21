## Per-gun tuning. Each gun gets a .tres of this so new guns are mostly data.
class_name WeaponData
extends Resource

@export var display_name: String = "Weapon"
## Rounds a full magazine holds.
@export var magazine_capacity: int = 15
## Minimum seconds between shots (semi-auto reset time).
@export var fire_interval: float = 0.12
## If true the slide/bolt locks back after the last round is fired.
@export var slide_locks_on_empty: bool = true
## Damage passed to whatever is hit.
@export var damage: float = 10.0
## Hitscan range in metres.
@export var max_range: float = 100.0
## Impulse (N·s) pushed into rigid bodies that get hit.
@export var hit_impulse: float = 2.0
## Visual recoil: how far (rad) the model kicks up, and how fast it recovers.
@export var recoil_angle: float = 0.12
@export var recoil_recover_time: float = 0.1
## Controller haptic pulse on each shot.
@export var haptic_amplitude: float = 0.8
@export var haptic_duration: float = 0.06
