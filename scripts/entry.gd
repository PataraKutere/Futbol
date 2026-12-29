extends Node
const Profile=preload("res://scripts/profile.gd")
func _ready() -> void:
	Profile.current=Profile.load_saved()
	get_tree().call_deferred("change_scene_to_file","res://creator.tscn" if Profile.current.is_empty() else "res://career.tscn")
