extends Area3D

signal weakpoint_hit(damage: int)


func apply_boss_hit(damage: int) -> void:
	weakpoint_hit.emit(damage)
