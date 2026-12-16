## The arena of the Trial of Arms (docs/design/10-trial-spec.md §8): built by
## tools/make_colosseum.gd from assets/arena/. East (+X) is the Gate of Death,
## where enemies come in, west the Gate of Life.
class_name Colosseum
extends Node3D

## The sand's half axes (m): the wall stands on this ellipse.
const HALF := Vector2(18.0, 13.0)
## Half the width of the gates' openings (m).
const GATE_HALF := 1.75
## Where a fighter waits in each tunnel, from the middle (m).
const TUNNEL_X := 21.5
## The most pixels the 3D view is drawn with.
const MAX_PIXELS := 2.4e6

@onready var gate_of_life: Portcullis = $GateOfLife
@onready var gate_of_death: Portcullis = $GateOfDeath


func _ready() -> void:
	# The sun is low and its shadows are the picture: a finer map and filter.
	RenderingServer.directional_shadow_atlas_set_size(8192, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
	var vp := get_viewport()
	vp.msaa_3d = Viewport.MSAA_2X
	vp.size_changed.connect(_fit_render_scale)
	_fit_render_scale()


## Caps the pixels the 3D view is drawn with: a full Retina screen is 5.5 million,
## three times what the frame time allows. The HUD stays sharp.
func _fit_render_scale() -> void:
	var vp := get_viewport()
	var size := vp.get_visible_rect().size
	if vp is Window:
		size = Vector2((vp as Window).size)
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
	vp.scaling_3d_scale = clampf(sqrt(MAX_PIXELS / maxf(size.x * size.y, 1.0)), 0.5, 1.0)


## Metres from `p` to the wall, along the line from the middle (negative: outside).
static func to_wall(p: Vector3) -> float:
	var flat := Vector2(p.x, p.z)
	if flat.length() < 0.001:
		return HALF.y
	return flat.length() * (1.0 / (flat / HALF).length() - 1.0)


## Where the player comes in: before the Gate of Life, facing the other.
func player_start() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(-13.0, 0.0, 0.0))


## In the tunnel behind the Gate of Death, facing the sand.
func enemy_start(side := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(TUNNEL_X, 0.0, side))
