extends RefCounted
## コースを横切る、光る細い帯（スタートの線とゴールの線）。レースと撮影モードの両方が、ここで置く。
## ゴールの線は、GOAL の門の市松の線より少し低い所にあり、最後の周は市松の線の下に隠れる。

const CourseBuilder := preload("res://scripts/course_builder.gd")
const LocalRaceMath := preload("res://scripts/local_race_math.gd")
const TrackMath := preload("res://scripts/track_math.gd")

const START_COLOR := Color(0.2, 0.85, 0.45)
const GOAL_COLOR := Color(0.95, 0.95, 0.95)
## 帯の厚さ・奥行き（m）と、コースの中心線からの高さ（m）。
const THICKNESS_M := 0.035
const DEPTH_M := 0.12
const LIFT_M := 0.14


## スタートの線を、そのレースのルートの出発点に置く。node は木に入っていること。
static func place_start(node: MeshInstance3D, track: Path3D, route: Dictionary) -> void:
	var pose := CourseBuilder.route_pose(track.curve, route, 0.0, LocalRaceMath.lap_length_m())
	if pose.is_empty():
		return
	_dress(node, START_COLOR)
	node.global_transform = track.global_transform * Transform3D(
		Basis.looking_at(pose["travel"], Vector3.UP), pose["position"] + Vector3.UP * LIFT_M
	)


## ゴールの線を、コースの中心線の path_distance の所に置く。node は木に入っていること。
static func place_goal(node: MeshInstance3D, track: Path3D, path_distance: float) -> void:
	var xf: Transform3D = track.curve.sample_baked_with_rotation(path_distance)
	var travel := -xf.basis.z
	travel.y = 0.0
	if travel.length_squared() < 1e-8:
		travel = Vector3(0.0, 0.0, -1.0)
	else:
		travel = travel.normalized()
	_dress(node, GOAL_COLOR)
	node.global_transform = track.global_transform * Transform3D(
		Basis.looking_at(travel, Vector3.UP), xf.origin + Vector3.UP * LIFT_M
	)


## 帯の形と、光る色。X＝コース横断、Z＝進む向きの幅。
static func _dress(node: MeshInstance3D, color: Color) -> void:
	var box := BoxMesh.new()
	box.size = Vector3(TrackMath.TRACK_WIDTH_M, THICKNESS_M, DEPTH_M)
	node.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color * 1.2
	mat.emission_energy_multiplier = 2.0
	node.material_override = mat
