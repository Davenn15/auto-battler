class_name UnitAccent
extends RefCounted
## Every unit's accent colour: the colour effects it didn't start with are drawn in, so they
## read as that unit's (a Beam given by Laser Optics, for one). It's the unit's Accent Color
## when set; otherwise picked from its sprite: the hue its most vivid pixels share most,
## brightened enough to show on the battlefield.
##
## Anything a unit gains later that has a colour of its own should ask for this.

## A pixel counts as vivid with at least this saturation and brightness.
const MIN_SATURATION := 0.35
const MIN_VALUE := 0.3
const HUE_BUCKETS := 24
## The colour comes out at least this bright and saturated, so it shows over the board.
const SHOWN_VALUE := 0.95
const SHOWN_SATURATION := 0.55
## For a sprite with no vivid pixels at all.
const FALLBACK := Color(0.85, 0.85, 0.9)

static var _cache := {}   # UnitData -> Color


## `data`'s accent colour (see the class comment).
static func of(data: UnitData) -> Color:
	if data == null:
		return FALLBACK
	if data.accent_color.a > 0.0:
		return data.accent_color
	if not _cache.has(data):
		_cache[data] = from_sprite(data.sprite)
	return _cache[data]


## The accent colour picked from `texture`: pixels are grouped by hue, each weighted by how
## vivid it is, and the heaviest group's average hue wins.
static func from_sprite(texture: Texture2D) -> Color:
	if texture == null:
		return FALLBACK
	var image := texture.get_image()
	if image == null:
		return FALLBACK
	if image.is_compressed():
		image.decompress()
	var weight := []
	var hue_x := []   # each bucket's hues as summed unit vectors, for a fair average
	var hue_y := []
	for i in HUE_BUCKETS:
		weight.append(0.0)
		hue_x.append(0.0)
		hue_y.append(0.0)
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			if c.a < 0.5 or c.s < MIN_SATURATION or c.v < MIN_VALUE:
				continue
			var w := c.s * c.v
			var bucket := int(c.h * HUE_BUCKETS) % HUE_BUCKETS
			weight[bucket] += w
			hue_x[bucket] += cos(c.h * TAU) * w
			hue_y[bucket] += sin(c.h * TAU) * w
	var best := -1
	for i in HUE_BUCKETS:
		if weight[i] > 0.0 and (best < 0 or weight[i] > weight[best]):
			best = i
	if best < 0:
		return FALLBACK
	var hue := fposmod(atan2(hue_y[best], hue_x[best]) / TAU, 1.0)
	return Color.from_hsv(hue, SHOWN_SATURATION, SHOWN_VALUE)
