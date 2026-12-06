extends RefCounted
## VTRのお祝い。スローは使わず、紙吹雪を指定した時刻から出し直す。

const Celebration := preload("res://scripts/presentation/finish_celebration.gd")
var _root: Node3D
var _shown := false

func clear() -> void:
	if is_instance_valid(_root):
		_root.free()
	_root = null
	_shown = false

func update(race: Node3D, at: float, over: bool) -> void:
	var tape: RefCounted = race.get("_replay_tape")
	var began := -1.0
	for event: Dictionary in tape.data["events"]:
		if event["kind"] == "celebration":
			began = float(event["t"])
			break
	var age := at - began
	var wanted := began >= 0.0 and age >= 0.0 and age < Celebration.CONFETTI_LIFETIME_S * 2.0 and not over
	if not wanted:
		clear()
		return
	if _shown:
		return
	_shown = true
	if bool(tape.data["header"]["course_only"]):
		return
	var track: Path3D = race.get("_track")
	var marker: Node3D = race.get("_goal_marker")
	var travel := -marker.global_transform.basis.z
	travel.y = 0.0
	var celebration := Celebration.new()
	celebration.play(track, marker.global_position, 15.0, travel, false)
	_root = track.get_node(Celebration.ROOT_NAME)
	for strip in _root.get_children():
		for particle: GPUParticles3D in strip.get_children():
			particle.preprocess = age

## 紙吹雪の速さ。VTRの再生速度に合わせる（0＝止める）。
func set_speed(scale: float) -> void:
	if not is_instance_valid(_root):
		return
	for strip in _root.get_children():
		for particle: GPUParticles3D in strip.get_children():
			particle.speed_scale = scale
