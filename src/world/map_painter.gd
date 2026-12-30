class_name MapPainter
extends RefCounted
## Paints a shaded, hand-inked looking map image of a world. Used by the in-game map.

const COLORS: Array[Color] = [
	Color("8a8a55"), Color("5f7047"), Color("3f5a3c"), Color("3a3f38"), Color("5b5a3c"), Color("7f7a72"), Color("c9ced2"), Color("8f7355")]
const SEA_SHALLOW := Color("56737a")
const SEA_DEEP := Color("223a48")
const INK := Color("241d16")

static func paint(w: WorldData, px: int) -> Image:
	var bytes := PackedByteArray()
	bytes.resize(px * px * 3)
	var g := WorldData.GRID
	var scale := float(g - 1) / px
	var k := 0
	for j in px:
		var gz := mini(int(j * scale), g - 2)
		for i in px:
			var gx := mini(int(i * scale), g - 2)
			var o := gz * g + gx
			var h := w.height[o]
			var c: Color
			var lake := w.lake_id[o]
			if h < 0.0:
				c = SEA_SHALLOW.lerp(SEA_DEEP, clampf(-h / 40.0, 0.0, 1.0))
				if h > -1.2:
					c = c.lerp(INK, 0.35)
			elif lake >= 0 and w.lakes[lake].level > h:
				c = Color("b8cdd6") if w.lakes[lake].frozen else SEA_SHALLOW.lerp(SEA_DEEP, 0.4)
			else:
				var r := 0.0
				var gr := 0.0
				var bl := 0.0
				for b in 8:
					var v := w.biome[o * 8 + b] / 255.0
					r += COLORS[b].r * v
					gr += COLORS[b].g * v
					bl += COLORS[b].b * v
				var sx := w.height[o + 1] - h
				var sz := w.height[o + g] - h
				var light := clampf(1.0 + (sx + sz) * 0.035, 0.45, 1.4)
				c = Color(r * light, gr * light, bl * light)
				if h > 300.0:
					c = c.lerp(Color(0.88, 0.9, 0.92) * light, clampf((h - 300.0) / 160.0, 0.0, 0.8))
			bytes[k] = int(clampf(c.r, 0.0, 1.0) * 255.0)
			bytes[k + 1] = int(clampf(c.g, 0.0, 1.0) * 255.0)
			bytes[k + 2] = int(clampf(c.b, 0.0, 1.0) * 255.0)
			k += 3
	var img := Image.create_from_data(px, px, false, Image.FORMAT_RGB8, bytes)
	for line in w.rivers:
		for i in range(0, line.size() - 4, 4):
			var a := (Vector2(line[i], line[i + 1]) + Vector2.ONE * WorldData.HALF) / WorldData.SIZE * px
			var b := (Vector2(line[i + 4], line[i + 5]) + Vector2.ONE * WorldData.HALF) / WorldData.SIZE * px
			var steps := int(a.distance_to(b)) + 1
			for s in steps + 1:
				var p := a.lerp(b, float(s) / steps)
				img.set_pixelv(Vector2i(p).clamp(Vector2i.ZERO, Vector2i(px - 1, px - 1)), Color("3f6470"))
	for line in w.roads:
		var run := 0.0
		for i in line.size() - 1:
			var a := (line[i] + Vector2.ONE * WorldData.HALF) / WorldData.SIZE * px
			var b := (line[i + 1] + Vector2.ONE * WorldData.HALF) / WorldData.SIZE * px
			var steps := int(a.distance_to(b)) + 1
			for s in steps:
				run += a.distance_to(b) / steps
				if fmod(run, 6.0) < 4.0:   # dashed, like a traveller's map
					img.set_pixelv(Vector2i(a.lerp(b, float(s) / steps)).clamp(Vector2i.ZERO, Vector2i(px - 1, px - 1)), Color("3a2517"))
	return img
