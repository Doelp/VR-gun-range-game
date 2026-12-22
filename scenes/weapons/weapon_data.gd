## Per-gun tuning. Each gun gets a .tres of this so new guns are mostly data.
class_name WeaponData
extends Resource

enum FireMode { SEMI, BURST, AUTO }

@export var display_name: String = "Weapon"
@export var fire_mode: FireMode = FireMode.SEMI
## Shots per trigger pull in BURST mode.
@export var burst_count: int = 3
## Bolt/pump action: no auto-cycling, rack after every shot.
@export var manual_action: bool = false
## Projectiles per shot (shotguns > 1) and their cone half-angle in degrees.
@export var pellets: int = 1
@export var spread_degrees: float = 0.0
## Rounds a full magazine holds.
@export var magazine_capacity: int = 15
## Minimum seconds between shots (60 / rounds per minute).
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
## Hitscan is gone: bullets fly. Speed (m/s) and drag (1/m, times speed squared).
@export var muzzle_velocity: float = 370.0
@export var drag: float = 0.0015
## Distance (m) the sights are zeroed for, and their height above the bore.
@export var zero_distance: float = 25.0
@export var sight_height: float = 0.03
## Recoil pattern: muzzle climb and random sideways kick per shot (rad), and
## how fast (rad/s) the gun settles again. Sustained fire walks upward.
@export var muzzle_climb: float = 0.012
@export var side_kick: float = 0.004
@export var climb_recovery: float = 0.09
## Extra haptic pulses after each shot (a heavy thud for big bores).
@export var haptic_pulses: int = 1
## Worked by sliding the support hand (pump shotguns).
@export var pump_action: bool = false
@export var shotgun_shells: bool = false
