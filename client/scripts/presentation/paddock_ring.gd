extends RefCounted
## パドックの楕円（土の道と白い柵）。レース前の見せ方と、撮影モードの両方が、ここで置き場所を決めて組み立てる。

const Parts := preload("res://scripts/presentation/venue_parts.gd")
const RaceVenue := preload("res://scripts/presentation/race_venue.gd")
const CourseBuilder := preload("res://scripts/course_builder.gd")
const LocalRaceMath := preload("res://scripts/local_race_math.gd")

const ROOT_NAME := "PaddockRing"
const HALF_LENGTH_M := RaceVenue.PADDOCK_HALF_LENGTH_M
const HALF_WIDTH_M := RaceVenue.PADDOCK_HALF_WIDTH_M
const INSIDE_M := RaceVenue.PADDOCK_INSIDE_M
## 土の道の幅と、道の外のふちから柵までの間。
const PATH_WIDTH_M := 3.0
const FENCE_GAP_M := 2.6
const COLOR_PATH := Color(0.62, 0.47, 0.32)
## 楕円を区切る数。
const PIECES := 48


## 楕円の置き場所。goal_position はゴールの門、gate_center はスタートのゲートの真ん中（高さもここに合わせる）。
## 返す値：center（楕円の真ん中）、forward（コースの進む向き）、right、stands_side（スタンドのある側）、
## view_dir（真ん中からスタンドのほう）、venue_center（コースの真ん中）。
static func frame(track: Path3D, route: Dictionary, goal_position: Vector3, gate_center: Vector3) -> Dictionary:
	var forward := Vector3.FORWARD
	var pose := CourseBuilder.route_pose(track.curve, route, 0.0, LocalRaceMath.lap_length_m())
	if not pose.is_empty():
		forward = track.global_transform.basis * (pose["travel"] as Vector3)
	forward.y = 0.0
	forward = forward.normalized()
	var right := forward.cross(Vector3.UP).normalized()
	var venue := Vector3.ZERO
	var points := track.curve.get_baked_points()
	for point in points:
		venue += track.to_global(point)
	venue /= maxf(float(points.size()), 1.0)
	var outward := gate_center - venue
	outward.y = 0.0
	var inward := venue - goal_position
	inward.y = 0.0
	var center := goal_position + inward.normalized() * INSIDE_M
	center.y = gate_center.y
	return {
		"center": center,
		"forward": forward,
		"right": right,
		"stands_side": right if right.dot(outward) > 0.0 else -right,
		"view_dir": -inward.normalized(),
		"venue_center": venue,
	}


## 楕円の上の点（u は 0〜1 で1周。長い辺は、コースの進む向きにそろえる）。
static func point(place: Dictionary, u: float) -> Vector3:
	var angle := TAU * u
	return (place["center"] as Vector3) + (place["forward"] as Vector3) * cos(angle) * HALF_LENGTH_M + (place["stands_side"] as Vector3) * sin(angle) * HALF_WIDTH_M


## 楕円の1周の長さ（m。おおよそ）。
static func length() -> float:
	return TAU * sqrt((HALF_LENGTH_M * HALF_LENGTH_M + HALF_WIDTH_M * HALF_WIDTH_M) * 0.5)


## 楕円の、その点での外向き（地面に平行、長さ1）。前後の点を結ぶ向きに直角で、真ん中から離れる側。
static func out_dir(place: Dictionary, u: float) -> Vector3:
	var step := 0.001
	var along := point(place, u + step) - point(place, u - step)
	var result := along.cross(Vector3.UP)
	result.y = 0.0
	result = result.normalized()
	if result.dot(point(place, u) - (place["center"] as Vector3)) < 0.0:
		result = -result
	return result


## 土の道と白い柵を組み立てて、parent の下に置く（parent が消えたら、いっしょに消える）。
## 楕円を区切った点ごとに外向きの向きを1つ決め、となりの区切りと同じ点を使う（カーブでも、道と柵が切れない）。
static func build(parent: Node, place: Dictionary) -> Node3D:
	var ring := Node3D.new()
	ring.name = ROOT_NAME
	parent.add_child(ring)
	var dirt_half := PATH_WIDTH_M * 0.5
	var fence_shift := dirt_half + FENCE_GAP_M
	var inner := PackedVector3Array()
	var outer := PackedVector3Array()
	var fence := PackedVector3Array()
	for i in PIECES:
		var at := point(place, float(i) / PIECES)
		var out := out_dir(place, float(i) / PIECES)
		inner.append(at - out * dirt_half)
		outer.append(at + out * dirt_half)
		fence.append(at + out * fence_shift)
	# 土の道：内と外の縁を結んだ、1枚のつながった輪（上の面）。
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in PIECES:
		var j := (i + 1) % PIECES
		for corner: Vector3 in [inner[i], outer[i], outer[j], inner[i], outer[j], inner[j]]:
			vertices.append(corner + Vector3.UP * 0.02)
			normals.append(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var shape := ArrayMesh.new()
	shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var dirt := Parts.material(COLOR_PATH)
	dirt.cull_mode = BaseMaterial3D.CULL_DISABLED
	Parts.mesh(ring, shape, dirt, Vector3.ZERO)
	# 柵は外側だけ（内側の芝生は、カメラを置く所。柵が手前に写らないように）。横木を2本と、継ぎ目に柱。
	var white := Parts.material(Parts.COLOR_WHITE)
	for i in PIECES:
		var a := fence[i]
		var b := fence[(i + 1) % PIECES]
		var along := b - a
		var yaw := rad_to_deg(atan2(along.x, along.z))
		# 横木の太さの分だけ長くして、継ぎ目の角を埋める。
		var piece_length := along.length() + 0.08
		for height in [0.45, 0.85]:
			Parts.box(ring, Vector3(0.06, 0.08, piece_length), (a + b) * 0.5 + Vector3.UP * height, white, Vector3(0.0, yaw, 0.0))
		Parts.box(ring, Vector3(0.1, 1.0, 0.1), a + Vector3.UP * 0.5, white)
	return ring
