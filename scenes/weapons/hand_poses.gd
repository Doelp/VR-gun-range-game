## Finger poses for hands on guns. Squeezing the trigger moves the index finger
## from the open pose to the closed one.
class_name HandPoses
extends RefCounted

const DIR := "res://addons/godot-xr-tools/hands/animations/%s/%s.res"


## `support` is the second hand, cupped under a handguard.
static func settings(left: bool, support: bool) -> XRToolsHandPoseSettings:
	var side := "left" if left else "right"
	var pose := XRToolsHandPoseSettings.new()
	pose.open_pose = load(DIR % [side, "Cup" if support else "Hold"])
	pose.closed_pose = load(DIR % [side, "Cup" if support else "Grip 5"])
	return pose
