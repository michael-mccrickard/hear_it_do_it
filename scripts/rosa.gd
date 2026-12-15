extends NpcFigure
## Rosa: the stand character with Wom1's art, mirrored so her reaching and
## pointing arm faces the fruit. Runs the stand in round 2 and arrives at the
## party, and judges the contest. All the behavior is in npc_figure.gd.


func _init() -> void:
	npc = "wom1"
	mirrored = true
