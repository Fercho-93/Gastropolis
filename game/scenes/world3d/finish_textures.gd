class_name FinishTextures
extends RefCounted
## Texturas de suelos, paredes y cuadros dibujadas por código (sin ficheros de imagen).
## Cada suelo cubre 2 × 2 casillas. Una muestra de pintura incluye el zócalo de la pared.

const SIZE := 128
static var _cache := {}


static func floor_texture(id: String) -> ImageTexture:
	return _cached("f_" + id, func(): return _pair("f", id)[0])


static func wall_texture(id: String) -> ImageTexture:
	return _cached("w_" + id, func(): return _pair("w", id)[0])


## La pintura y sus cuarterones se ven igual en el catálogo, en el muro y en el murete bajo.
static func wall_sample(def: Dictionary) -> ImageTexture:
	if not def.has("zocalo"):
		return wall_texture(def["id"])
	return _cached("p_" + def["id"], func():
		return _paint_image(Color(def["color"]), Color(def["zocalo"])))


static func art_texture(id: String) -> ImageTexture:
	return _cached("a_" + id, func(): return _art_image(id))


## Relieve de un suelo o pared (para finish.gdshader): pendiente de la altura en R y G y en A
## cuánto brilla cada punto. `polish` es la rugosidad de la cara de la pieza dividida por la
## de las juntas (1 = igual de mate; 0,4 = la pieza brilla mucho más que la junta). Null si
## el acabado es liso (pintura, vinilo).
static func relief_texture(kind: String, id: String, polish: float = 1.0) -> ImageTexture:
	return _cached("r_%s_%s_%.2f" % [kind, id, polish], func():
		var height: PackedFloat32Array = _pair(kind, id)[1]
		return null if height.is_empty() else _relief_image(height, polish))


static func _cached(key: String, make: Callable) -> ImageTexture:
	if not _cache.has(key):
		var img: Image = make.call()
		if img != null:
			img.generate_mipmaps()
		_cache[key] = ImageTexture.create_from_image(img) if img != null else null
	return _cache[key]


## Color y altura (0 = fondo de la junta, 1 = cara de la pieza) de un acabado: "f" suelo, "w"
## pared. Se dibujan a la vez para que el relieve case con el dibujo. Altura vacía = liso.
static var _pairs := {}


static func _pair(kind: String, id: String) -> Array:
	var key := kind + "_" + id
	if not _pairs.has(key):
		var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
		var height := PackedFloat32Array()
		height.resize(SIZE * SIZE)
		height.fill(1.0)
		var relief := _floor_image(img, height, id) if kind == "f" else _wall_image(img, height, id)
		if kind == "w" and not relief and id not in WALL_TEXTURED:
			img = null
		_pairs[key] = [img, height if relief else PackedFloat32Array()]
	return _pairs[key]


## Pendientes de la altura (con vuelta al otro lado: la textura se repite sin costuras).
static func _relief_image(height: PackedFloat32Array, polish: float) -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			var gx := (height[y * SIZE + (x + 1) % SIZE] - height[y * SIZE + (x + SIZE - 1) % SIZE]) * 0.5
			var gy := (height[((y + 1) % SIZE) * SIZE + x] - height[((y + SIZE - 1) % SIZE) * SIZE + x]) * 0.5
			var h := height[y * SIZE + x]
			var shine := lerpf(1.0, polish, smoothstep(0.35, 0.85, h))
			img.set_pixel(x, y, Color(clampf(0.5 + gx * 0.5, 0.0, 1.0), clampf(0.5 + gy * 0.5, 0.0, 1.0), 0.5, shine))
	return img


# --- Suelos ------------------------------------------------------------------------------

## Dibuja el suelo `id` en `img` y su altura en `height`. Devuelve si tiene relieve.
static func _floor_image(img: Image, height: PackedFloat32Array, id: String) -> bool:
	var grain := _noise(7, 0.03)
	var fine := _noise(11, 0.35)
	match id:
		"barro", "hidraulico", "damero":
			_paving(img, height, id, grain, fine)
		"cesped":
			# Hierba del solar: verdes que varían a manchas, con briznas más claras y oscuras.
			var patches := _noise(53, 0.04)
			for y in SIZE:
				for x in SIZE:
					var n := grain.get_pixel(x, y).r - 0.5
					var f := fine.get_pixel(x, y).r - 0.5
					var m := patches.get_pixel(x, y).r - 0.5
					var g := 0.58 + n * 0.1 + f * 0.16 + m * 0.08
					img.set_pixel(x, y, Color(g * 0.62, g, g * 0.42))
					height[y * SIZE + x] = 0.5 + f * 0.8
		"obra":
			# Solera de hormigón en bruto: gris irregular, con motas, poros y alguna mancha.
			var stains := _noise(41, 0.05)
			for y in SIZE:
				for x in SIZE:
					var n := grain.get_pixel(x, y).r - 0.5
					var f := fine.get_pixel(x, y).r - 0.5
					var m := stains.get_pixel(x, y).r
					var v := 0.6 + n * 0.12 + f * 0.1 - smoothstep(0.6, 0.75, m) * 0.06
					var h := 0.8 + f * 0.2
					if f > 0.42:
						v -= 0.12  # poros
						h = 0.2
					img.set_pixel(x, y, Color(v, v - 0.005, v - 0.02))
					height[y * SIZE + x] = h
		"madera_natural":
			_planks(img, height, fine, 4, 2, [Color("9c6a42"), Color("8f5f39"), Color("a6744a"), Color("86593a"), Color("a06d44")], Color("5e3a1c"), 0.5, 101)
		"tarima":
			_planks(img, height, fine, 3, 1, [Color("d8b98a"), Color("ccae7e"), Color("dfc294"), Color("d2b284"), Color("d6b688")], Color("b8996a"), 0.3, 202)
		"microcemento":
			# Llana: manchas grandes y suaves y alguna pasada más clara.
			var trowel := _noise(61, 0.012)
			for y in SIZE:
				for x in SIZE:
					var n := grain.get_pixel(x, y).r - 0.5
					var f := fine.get_pixel(x, y).r - 0.5
					var t := trowel.get_pixel(x, y).r - 0.5
					var v := 0.72 + n * 0.14 + f * 0.035 + t * 0.06
					img.set_pixel(x, y, Color(v, v + 0.01, v + 0.025))
					height[y * SIZE + x] = 0.85 + n * 0.12
		"gres":
			# Losas grandes de piedra clara con vetas, junta fina y canto algo redondeado.
			var veins := _noise(23, 0.02)
			for y in SIZE:
				for x in SIZE:
					var n := veins.get_pixel(x, y).r
					var vein := 1.0 - smoothstep(0.0, 0.05, absf(n - 0.5))
					var v := 0.92 - vein * 0.13 + (fine.get_pixel(x, y).r - 0.5) * 0.03
					var c := Color(v, v - 0.005, v - 0.02)
					var h := _tile_height(x, y, SIZE, 1.0, 3.0)
					if h < 0.3:
						c = c.darkened(0.12)
					img.set_pixel(x, y, c)
					height[y * SIZE + x] = h
		"cocina":
			# Baldosa de cocina: piezas de medio metro con junta gris y canto.
			var tile_px := 32
			for y in SIZE:
				for x in SIZE:
					var tile := Vector2i(x / tile_px, y / tile_px)
					var tone := 0.98 + float(((tile.x * 7 + tile.y * 13) % 5)) * 0.008 + (fine.get_pixel(x, y).r - 0.5) * 0.03
					var c := Color("d3e3e5") * tone
					c.a = 1.0
					var h := _tile_height(x, y, tile_px, 1.5, 3.0)
					if h < 0.3:
						c = Color("aebfc2")
					img.set_pixel(x, y, c)
					height[y * SIZE + x] = h
		"oficina":
			# Moqueta: fibras finas con un leve dibujo de pasadas.
			var rows := _noise(71, 0.5)
			for y in SIZE:
				for x in SIZE:
					var f := fine.get_pixel(x, y).r - 0.5
					var r := rows.get_pixel(x, (y * 3) % SIZE).r - 0.5
					var base := Color("5d6b82")
					var v := 1.0 + f * 0.3 + r * 0.12
					img.set_pixel(x, y, Color(base.r * v, base.g * v, base.b * v))
					height[y * SIZE + x] = 0.5 + f * 0.7 + r * 0.3
		_:  # vinílico: lámina continua crema, sin juntas, con un leve moteado
			for y in SIZE:
				for x in SIZE:
					var base := Color("dccbb0")
					var n := (grain.get_pixel(x, y).r - 0.5) * 0.05
					var f := (fine.get_pixel(x, y).r - 0.5) * 0.018
					img.set_pixel(x, y, Color(base.r + n + f, base.g + n + f, base.b + n * 0.8 + f))
			return false
	return true


## Cuatro losetas por eje. En el barro, la distancia a la esquina recorta un octógono y
## deja sitio a la pieza azul. En el damero giramos las coordenadas, incluidas las juntas.
static func _paving(img: Image, height: PackedFloat32Array, id: String, grain: Image, fine: Image) -> void:
	var clay := [Color("bb6d49"), Color("d98b5f"), Color("c57a53"), Color("ce7952"), Color("d2835e")]
	var joint := Color("ceb697") if id == "barro" else Color("b7ada0")
	for y in SIZE:
		for x in SIZE:
			var u := x + y if id == "damero" else x
			var v := y - x + SIZE if id == "damero" else y
			var dx := mini(u % 32, 32 - u % 32)
			var dy := mini(v % 32, 32 - v % 32)
			var edge := float(mini(dx, dy))
			var base: Color
			match id:
				"barro":
					var diagonal := (dx + dy - 7.5) * 0.7071
					if diagonal < 0:
						edge = -diagonal
						base = Color("326471")
					else:
						edge = minf(edge, diagonal)
						base = clay[(x / 32 * 3 + y / 32 * 2) % clay.size()]
				"damero":
					base = Color("f7ead3") if (u / 32 + v / 32) % 2 == 0 else Color("4a6666")
				"hidraulico":
					base = _rosette(x, y)
			var n := grain.get_pixel(x, y).r - 0.5
			var f := fine.get_pixel(x, y).r - 0.5
			var h := smoothstep(0.0, 2.5, edge)
			var tone := 1.0 + n * (0.13 if id == "barro" else 0.06) + f * 0.06
			var c := Color(base.r * tone, base.g * tone, base.b * tone)
			img.set_pixel(x, y, joint.lerp(c, smoothstep(0.05, 1.15, edge)))
			height[y * SIZE + x] = h * (0.94 + n * 0.08 + f * 0.03)


## Cada pieza lleva un cuarto de flor. Al reflejarlo en los dos ejes se cierran los
## pétalos, y el ocre de las esquinas enlaza con la flor vecina.
static func _rosette(x: int, y: int) -> Color:
	# Los centros de las casillas están en los enteros del mundo. Así la flor queda
	# completa incluso cuando solo se pinta una casilla bajo una mesa.
	var u := absf((x + 32) % 64 - 32.0)
	var v := absf((y + 32) % 64 - 32.0)
	var r := Vector2(u, v).length()
	if r < 5.0 or u + v > 54.0:
		return Color("d59545")
	if (r > 25.0 and r < 28.0) or (r > 6.0 and r < 9.0):
		return Color("325b71")
	var petal := Vector2((maxf(u, v) - 16.0) / 7.0, minf(u, v) / 5.0)
	if petal.length_squared() < 1.0:
		return Color("488787")
	if absf(u - v) + absf(r - 17.0) * 0.7 < 5.0:
		return Color("325b71")
	return Color("f1e4c9")


## Altura de una baldosa cuadrada de `tile` píxeles: 0 en la junta (de `joint` píxeles) y 1 en
## la cara, subiendo en un canto de `bevel` píxeles.
static func _tile_height(x: int, y: int, tile: int, joint: float, bevel: float) -> float:
	var dx := minf(float(x % tile), float(tile - x % tile)) - joint * 0.5
	var dy := minf(float(y % tile), float(tile - y % tile)) - joint * 0.5
	return smoothstep(0.0, bevel, minf(dx, dy))


## Tablas que corren a lo ancho, `count` filas con `cuts` juntas de testa por fila en sitios
## distintos, cada tabla de un tono, con veta, algún nudo y el canto biselado.
static func _planks(img: Image, height: PackedFloat32Array, fine: Image, count: int, cuts: int, palette: Array, joint: Color, grain_strength: float, seed_value: int) -> void:
	var h := SIZE / count
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var streaks := _noise(seed_value, 0.06)
	# Juntas de testa de cada fila y tono de cada tabla.
	var row_cuts := []
	var tones := []
	var knots := []
	for row in count:
		var cuts_here: Array[int] = []
		var start := rng.randi_range(0, SIZE - 1)
		for k in cuts:
			cuts_here.append((start + k * SIZE / cuts + rng.randi_range(-10, 10)) % SIZE)
		cuts_here.sort()
		row_cuts.append(cuts_here)
		var row_tones := []
		for k in cuts + 1:
			row_tones.append((palette[rng.randi() % palette.size()] as Color) * rng.randf_range(0.95, 1.05))
		tones.append(row_tones)
		if rng.randf() < 0.6:
			knots.append(Vector2(rng.randf_range(0, SIZE), row * h + h * rng.randf_range(0.3, 0.7)))
	for y in SIZE:
		# La última fila se queda con los píxeles que sobran si SIZE no se divide justo.
		var row := mini(y / h, count - 1)
		var cuts_here: Array = row_cuts[row]
		var row_h := h if row < count - 1 else SIZE - h * (count - 1)
		var in_row := y - row * h
		var edge_y := minf(float(in_row), float(row_h - 1 - in_row))
		for x in SIZE:
			# Qué tabla de la fila es (por las juntas de testa) y lo cerca que está la junta.
			var plank := 0
			var edge_x := 999.0
			for k in cuts_here.size():
				var cut: int = cuts_here[k]
				if x >= cut:
					plank = k + 1
				var d := absi(x - cut)
				edge_x = minf(edge_x, float(mini(d, SIZE - d)))
			if plank == cuts_here.size():
				plank = 0  # la última tabla sigue en la primera al dar la vuelta
			var base: Color = tones[row][plank]
			# Veta: ruido estirado a lo largo de la tabla, más rayas finas.
			var streak := streaks.get_pixel((x * 1 + row * 37) % SIZE, (y * 5 + row * 17) % SIZE).r - 0.5
			var f := fine.get_pixel(x, y).r - 0.5
			var v := 1.0 + streak * grain_strength * 0.5 + f * 0.05
			var c := Color(base.r * v, base.g * v, base.b * v)
			for knot in knots:
				var kd := Vector2((x - knot.x) * 0.35, y - knot.y).length()
				if kd < 3.5:
					c = c.darkened(0.25 * (1.0 - kd / 3.5))
			var hh := smoothstep(0.0, 2.0, minf(edge_y, edge_x)) * (0.92 + streak * 0.16)
			if edge_y < 0.5 or edge_x < 0.5:
				c = joint
			img.set_pixel(x, y, c)
			height[y * SIZE + x] = hh


# --- Paredes -----------------------------------------------------------------------------

## Paredes con relieve propio. El color de las pinturas se define en el catálogo.
const WALL_TEXTURED := ["obra", "ladrillo", "azulejo", "madera", "vidriado"]


## El paño completo ocupa una textura de alto. Pinceladas a la cal, moldura y paneles
## rehundidos con un canto en sombra y otro claro, sin añadir mallas por cada cuarterón.
static func _paint_image(paint: Color, panel: Color) -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var lime := _noise(87, 0.035)
	for y in SIZE:
		for x in SIZE:
			var c := paint
			if y >= 76:
				var dx := mini(x % 32, 31 - x % 32)
				var dy := mini(y - 76, 118 - y)
				var d := mini(dx, dy)
				c = panel
				if d == 4 or d == 5:
					var shade := x % 32 < 16 if dx < dy else y < 97
					c = panel.darkened(0.23) if shade else panel.lightened(0.18)
				elif d > 5 or y >= 118:
					c = panel.darkened(0.08)
			elif y >= 73:
				c = Color("fbf8f2")
			var n := (lime.get_pixel(x, y).r - 0.5) * 0.055
			img.set_pixel(x, y, Color(c.r + n, c.g + n, c.b + n))
	return img


## Degradado redondo oscuro en el centro y transparente en el borde (sombra de contacto).
static func blob_texture() -> ImageTexture:
	return _cached("blob", func():
		var n := 64
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var d := Vector2(x - n / 2.0 + 0.5, y - n / 2.0 + 0.5).length() / (n / 2.0)
				img.set_pixel(x, y, Color(0.08, 0.06, 0.05, 0.55 * pow(clampf(1.0 - d, 0.0, 1.0), 1.4)))
		return img)


## Casilla marcada del modo construir: cuadrado de esquinas redondeadas, relleno suave y
## borde más fuerte (se tiñe con el color del material: verde, rojo, blanco...).
static func tile_mark_texture() -> ImageTexture:
	return _cached("marca", func():
		var n := 64
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var half := n / 2.0
		var radius := 9.0
		for y in n:
			for x in n:
				# Distancia al borde de un cuadrado redondeado (negativa dentro).
				var q := Vector2(absf(x + 0.5 - half), absf(y + 0.5 - half)) - Vector2(half - 1.5 - radius, half - 1.5 - radius)
				var d := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - radius
				var inside := 1.0 - smoothstep(-0.5, 0.5, d)
				var border := 1.0 - smoothstep(2.5, 4.0, -d)
				img.set_pixel(x, y, Color(1, 1, 1, inside * lerpf(0.55, 1.0, border)))
		return img)


## Degradado lineal: oscuro arriba, transparente abajo (sombra al pie de las paredes).
static func edge_texture() -> ImageTexture:
	return _cached("edge", func():
		var img := Image.create(4, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 4:
				img.set_pixel(x, y, Color(0.08, 0.06, 0.05, 0.42 * pow(1.0 - y / 63.0, 2.0)))
		return img)


## Dibuja la pared `id` en `img` y su altura en `height`. Devuelve si tiene relieve.
static func _wall_image(img: Image, height: PackedFloat32Array, id: String) -> bool:
	var fine := _noise(31, 0.4)
	match id:
		"vidriado":
			# Baldosines verticales. El esmalte se acumula en el canto y ondula en la cara.
			var glaze := _noise(91, 0.09)
			for y in SIZE:
				for x in SIZE:
					var edge := mini(mini(x % 16, 16 - x % 16), mini(y % 32, 32 - y % 32))
					var h := smoothstep(0.0, 2.5, edge)
					var n := glaze.get_pixel(x, y).r - 0.5
					var tone := float((x / 16 * 3 + y / 32 * 5) % 7) / 6.0
					var c := Color("276760").lerp(Color("65a99a"), tone).darkened((1.0 - h) * 0.3)
					c = Color(c.r + n * 0.08, c.g + n * 0.12, c.b + n * 0.12)
					img.set_pixel(x, y, Color("d4d8c6") if edge == 0 else c)
					height[y * SIZE + x] = h * (0.9 + n * 0.18)
		"obra":
			# Bloque de hormigón sin enlucir: piezas grandes y grises con junta de mortero.
			var h := SIZE / 4
			for y in SIZE:
				var row := y / h
				var offset := 0 if row % 2 == 0 else 32
				for x in SIZE:
					var bx := (x + offset) % 64
					var block := Vector2i((x + offset) / 64, row)
					var tone := 0.62 + float((block.x * 3 + block.y * 7) % 5) * 0.018
					var f := (fine.get_pixel(x, y).r - 0.5) * 0.12
					var c := Color(tone + f, tone + f - 0.005, tone + f - 0.015)
					var edge := minf(minf(float(y % h), float(h - 1 - y % h)), minf(float(bx), float(63 - bx)))
					if y % h < 2 or bx < 2:
						c = Color("8d8a85")
					img.set_pixel(x, y, c)
					height[y * SIZE + x] = smoothstep(1.0, 3.0, edge) * (0.9 + f)
		"ladrillo":
			var rows := 8
			var h := SIZE / rows
			for y in SIZE:
				var row := y / h
				var offset := 0 if row % 2 == 0 else 16
				for x in SIZE:
					var bx := (x + offset) % 32
					var brick := Vector2i((x + offset) / 32, row)
					var tone := 0.88 + float((brick.x * 5 + brick.y * 11) % 7) * 0.035
					var base := Color("b5654a")
					var f := (fine.get_pixel(x, y).r - 0.5) * 0.16
					var c := Color(base.r * tone + f, base.g * tone + f, base.b * tone + f)
					# Los bordes del ladrillo, algo más oscuros (quemados).
					var edge := minf(minf(float(y % h), float(h - 1 - y % h)), minf(float(bx), float(31 - bx)))
					c = c.darkened(0.08 * (1.0 - smoothstep(1.5, 4.0, edge)))
					if y % h < 2 or bx < 2:
						c = Color("d9cfc2")
					img.set_pixel(x, y, c)
					height[y * SIZE + x] = smoothstep(1.0, 2.5, edge) * (0.85 + f * 0.9)
		"azulejo":
			for y in SIZE:
				for x in SIZE:
					var c := Color("f4f6f7")
					var f := (fine.get_pixel(x, y).r - 0.5) * 0.03
					c = Color(c.r + f, c.g + f, c.b + f)
					var hh := _tile_height(x, y, 16, 1.0, 2.0)
					if hh < 0.3:
						c = Color("cfd6d9")
					img.set_pixel(x, y, c)
					height[y * SIZE + x] = hh
		"madera":
			# Friso de listones verticales con ranura entre ellos.
			for y in SIZE:
				for x in SIZE:
					var slat := x / 16
					var tone := 0.9 + float((slat * 7) % 5) * 0.045
					var base := Color("a8764a")
					var f := (fine.get_pixel(x, (y / 4) % SIZE).r - 0.5) * 0.1
					var c := Color(base.r * tone + f, base.g * tone + f, base.b * tone + f)
					var edge := minf(float(x % 16), float(15 - x % 16))
					if x % 16 < 2:
						c = Color("5e3a1c")
					img.set_pixel(x, y, c)
					height[y * SIZE + x] = smoothstep(1.0, 3.0, edge) * (0.9 + f)
		_:
			return false
	return true


# --- Cuadros -----------------------------------------------------------------------------

static func _art_image(id: String) -> Image:
	var w := 96
	var h := 72
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	match id:
		"cuadro_paisaje":
			for y in h:
				var t := float(y) / h
				var sky := Color("7fb2e5").lerp(Color("f6d3a0"), t * 1.4)
				for x in w:
					img.set_pixel(x, y, sky)
			img.fill_rect(Rect2i(0, 0, 0, 0), Color.WHITE)
			_disc(img, Vector2(66, 28), 9.0, Color("ffe9a8"))
			for x in w:
				var hill1 := 46.0 + sin(x * 0.07) * 7.0
				var hill2 := 54.0 + sin(x * 0.11 + 2.0) * 5.0
				for y in range(int(hill1), h):
					img.set_pixel(x, y, Color("5b8c6a"))
				for y in range(int(hill2), h):
					img.set_pixel(x, y, Color("3f6b4f"))
		"cuadro_abstracto":
			img.fill(Color("f4ecdc"))
			var palette := [Color("d1495b"), Color("edae49"), Color("00798c"), Color("30638e"), Color("1d3557")]
			for i in 9:
				var c: Color = palette[rng.randi() % palette.size()]
				if i % 2 == 0:
					img.fill_rect(Rect2i(rng.randi_range(0, w - 30), rng.randi_range(0, h - 24), rng.randi_range(14, 34), rng.randi_range(10, 28)), c)
				else:
					_disc(img, Vector2(rng.randf_range(10, w - 10), rng.randf_range(10, h - 10)), rng.randf_range(6, 15), c)
		"fotos":
			img.fill(Color(0, 0, 0, 0))
			var tones := [Color("c9b79c"), Color("9db4c0"), Color("d4a5a5")]
			for i in 3:
				var x0 := 2 + i * 31
				img.fill_rect(Rect2i(x0, 12, 28, 40), Color("fbfbf8"))
				img.fill_rect(Rect2i(x0 + 3, 15, 22, 28), tones[i])
				_disc(img, Vector2(x0 + 14, 27), 6.0, tones[i].darkened(0.25))
		"espejo":
			for y in h:
				for x in w:
					var d := float(x + y) / (w + h)
					var c := Color("dff0f7").lerp(Color("b8d6e6"), d)
					if absi((x + y) - 70) < 5 or absi((x + y) - 96) < 2:
						c = c.lightened(0.45)
					img.set_pixel(x, y, c)
		"reloj":
			img.fill(Color(0, 0, 0, 0))
			var c := Vector2(w / 2.0, h / 2.0)
			_disc(img, c, 33.0, Color("2b2f3a"))
			_disc(img, c, 30.0, Color("fbf7ee"))
			for i in 12:
				var a := i * TAU / 12.0
				var p := c + Vector2(sin(a), -cos(a)) * 25.0
				_disc(img, p, 1.8, Color("2b2f3a"))
			for k in [[-0.5, 16.0], [1.9, 23.0]]:
				for s in range(0, int(k[1])):
					var p := c + Vector2(sin(k[0]), -cos(k[0])) * float(s)
					_disc(img, p, 1.3, Color("2b2f3a"))
		_:
			img.fill(Color("cccccc"))
	return img


static func _disc(img: Image, center: Vector2, radius: float, color: Color) -> void:
	for y in range(maxi(0, int(center.y - radius)), mini(img.get_height(), int(center.y + radius) + 1)):
		for x in range(maxi(0, int(center.x - radius)), mini(img.get_width(), int(center.x + radius) + 1)):
			if Vector2(x, y).distance_to(center) <= radius:
				img.set_pixel(x, y, color)


static func _noise(seed_value: int, frequency: float) -> Image:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = frequency
	return n.get_seamless_image(SIZE, SIZE)
