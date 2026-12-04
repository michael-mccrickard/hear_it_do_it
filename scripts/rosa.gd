extends "res://scripts/vendor.gd"
## Rosa: the stand character with Wom1's art, mirrored so her reaching and
## pointing arm faces the fruit. Runs the stand in round 2 and arrives at the
## party. All the behavior is in vendor.gd.


func _init() -> void:
	character = "wom1"
	mirrored = true
