class_name Island
extends RefCounted
## The shape of the island: one height function used by the terrain mesh, its
## collision, and everything placed on it (trees, rocks, the road), so they
## all agree. Heights come from noise hills inside an island mask, sinking to
## the sea floor at the edge, and are pressed flat around the house plot, along
## the road and under the town.

const SEA_LEVEL := -1.6
const FLAT := -0.06  # the plot, road and town: just under the house floor (y = 0)

## Terrain covers this square, sampled every STEP metres.
const ORIGIN := Vector2(-170.0, -200.0)
const SIZE := 420.0
const STEP := 2.0
const CENTER := Vector2(40.0, 10.0)  # middle of the island
const RADIUS := 150.0  # land out to here, beach, then the sea floor drops

## Flat areas (x0, z0, x1, z1) with how far the slope back to the hills runs.
const PLOT := Rect2(-18.0, -15.0, 44.0, 35.0)  # house, yard, garage
const TOWN := Rect2(74.0, 2.0, 76.0, 52.0)  # the fuel station is at its west end
const FLAT_BLEND := 14.0
## Road centre line, from in front of the house out to the town square.
const ROAD := [Vector2(-9.0, 24.0), Vector2(15.0, 24.0), Vector2(45.0, 27.5), Vector2(75.0, 24.0), Vector2(100.0, 26.0), Vector2(146.0, 26.0)]
const ROAD_HALF_WIDTH := 3.5

var verts_per_side: int
var heights := PackedFloat32Array()
var _noise := FastNoiseLite.new()
var _detail := FastNoiseLite.new()


func _init(seed_value := 7) -> void:
	_noise.seed = seed_value
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.011
	_noise.fractal_octaves = 4
	_detail.seed = seed_value + 1
	_detail.frequency = 0.08
	verts_per_side = int(SIZE / STEP) + 1
	heights.resize(verts_per_side * verts_per_side)
	for j in verts_per_side:
		for i in verts_per_side:
			heights[j * verts_per_side + i] = _raw_height(ORIGIN.x + i * STEP, ORIGIN.y + j * STEP)


## Ground height at any point (bilinear between the grid samples).
func height_at(x: float, z: float) -> float:
	var fx := clampf((x - ORIGIN.x) / STEP, 0.0, verts_per_side - 1.001)
	var fz := clampf((z - ORIGIN.y) / STEP, 0.0, verts_per_side - 1.001)
	var i := int(fx)
	var j := int(fz)
	var tx := fx - i
	var tz := fz - j
	var a := heights[j * verts_per_side + i]
	var b := heights[j * verts_per_side + i + 1]
	var c := heights[(j + 1) * verts_per_side + i]
	var d := heights[(j + 1) * verts_per_side + i + 1]
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), tz)


## 0 on open land, 1 on the plot, road or town (and the blend in between).
static func flatness(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var d := minf(_rect_distance(PLOT, p), _rect_distance(TOWN, p))
	d = minf(d, maxf(0.0, road_distance(p) - ROAD_HALF_WIDTH - 1.5))
	return 1.0 - smoothstep(0.0, FLAT_BLEND, d)


static func road_distance(p: Vector2) -> float:
	var best := INF
	for k in ROAD.size() - 1:
		best = minf(best, _segment_distance(p, ROAD[k], ROAD[k + 1]))
	return best


## True where nothing should grow (plot, road, town, beach).
func is_built_or_beach(x: float, z: float) -> bool:
	return flatness(x, z) > 0.05 or height_at(x, z) < 0.6


func _raw_height(x: float, z: float) -> float:
	var from_center := Vector2(x, z).distance_to(CENTER)
	var land := 1.0 - smoothstep(RADIUS - 25.0, RADIUS + 18.0, from_center)
	var hills := 0.4 + maxf(0.0, _noise.get_noise_2d(x, z) + 0.15) * 20.0 + _detail.get_noise_2d(x, z) * 0.35
	# Hills grow away from the house, so the plot sits in a gentle valley.
	hills *= smoothstep(20.0, 70.0, Vector2(x, z).distance_to(Vector2(4.0, 2.0)))
	var h := lerpf(-9.0, hills, land)
	# Beach: a gentle shelf around the shore.
	return lerpf(h, FLAT, flatness(x, z))


static func _rect_distance(r: Rect2, p: Vector2) -> float:
	var dx := maxf(maxf(r.position.x - p.x, 0.0), p.x - r.end.x)
	var dz := maxf(maxf(r.position.y - p.y, 0.0), p.y - r.end.y)
	return Vector2(dx, dz).length()


static func _segment_distance(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)
