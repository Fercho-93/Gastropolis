class_name MainMenu
extends Control
## Menú principal: es lo primero al abrir el juego (sin pantalla de presentación).
## A la izquierda, el logotipo; a la derecha, los botones sobre tarjetas de cristal:
##  - Continuar: sigue por el guardado más reciente (solo si hay alguno).
##  - Nueva partida: a elegir barrio y local.
##  - Cargar partida: la lista de partidas y sus guardados (SaveBrowser).
## Los botones se rehacen cada vez que cambia lo guardado (SaveLibrary.changed): si se
## borran todas las partidas, «Continuar» desaparece al momento.

const NEW_GAME_SCENE := "res://scenes/start/start_screen.tscn"
## Ancho de la columna de botones.
const MENU_WIDTH := 660.0

## Luces suaves que flotan hacia arriba sobre el cielo y un resplandor detrás del logotipo.
const GLOW_SHADER := """
shader_type canvas_item;
uniform vec2 aspect = vec2(1.78, 1.0);
float hash(float n) { return fract(sin(n * 91.345) * 47453.21); }
void fragment() {
	vec2 p = UV * aspect;
	float a = smoothstep(0.62, 0.0, distance(p, vec2(0.27, 0.45) * aspect)) * 0.55;
	for (int i = 0; i < 16; i++) {
		float f = float(i);
		float speed = 0.012 + hash(f + 3.0) * 0.02;
		float y = 1.15 - fract(hash(f + 7.0) + TIME * speed) * 1.3;
		float x = hash(f) + sin(TIME * 0.3 + f) * 0.015;
		float r = 0.008 + hash(f + 11.0) * 0.03;
		float d = distance(p, vec2(x, y) * aspect);
		a += smoothstep(r, r * 0.15, d) * (0.16 + hash(f + 5.0) * 0.22);
	}
	COLOR = vec4(1.0, 1.0, 1.0, clamp(a, 0.0, 0.85));
}
"""

var _browser: SaveBrowser
var _logo: GameLogo
var _menu: VBoxContainer
var _glow: ColorRect


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	StartScreen.add_backdrop(self)
	_glow = ColorRect.new()
	_glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glow_mat := ShaderMaterial.new()
	glow_mat.shader = Shader.new()
	glow_mat.shader.code = GLOW_SHADER
	_glow.material = glow_mat
	add_child(_glow)
	resized.connect(_on_resized)

	var logo_area := CenterContainer.new()
	logo_area.anchor_right = 0.54
	logo_area.offset_left = 90  # deja sitio al botón «Pruebas» del borde izquierdo
	logo_area.anchor_bottom = 1.0
	logo_area.offset_bottom = -30
	logo_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(logo_area)
	_logo = GameLogo.new(1.0)
	logo_area.add_child(_logo)

	var menu_area := CenterContainer.new()
	menu_area.anchor_left = 0.54
	menu_area.anchor_right = 1.0
	menu_area.anchor_bottom = 1.0
	menu_area.offset_right = -70
	menu_area.offset_bottom = -30
	add_child(menu_area)
	_menu = VBoxContainer.new()
	_menu.custom_minimum_size = Vector2(MENU_WIDTH, 0)
	_menu.add_theme_constant_override("separation", 20)
	menu_area.add_child(_menu)

	Game.library.changed.connect(_on_saves_changed)
	_build_menu(true)
	_on_resized()
	_logo.play_intro(0.15)
	_fade_in()


func _on_resized() -> void:
	if _glow and size.y > 0.0:
		(_glow.material as ShaderMaterial).set_shader_parameter("aspect", Vector2(size.x / size.y, 1.0))


## Entra desde blanco, como si se encendiera la luz.
func _fade_in() -> void:
	var veil := ColorRect.new()
	veil.color = Color.WHITE
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	var t := veil.create_tween()
	t.tween_property(veil, "color:a", 0.0, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_callback(veil.queue_free)


func _on_saves_changed() -> void:
	_build_menu.call_deferred(false)


## Pone los botones según lo que haya guardado. animate: entrada escalonada (al abrir).
func _build_menu(animate: bool) -> void:
	for child in _menu.get_children():
		_menu.remove_child(child)
		child.queue_free()
	var latest := Game.latest_save()
	var has_saves := not latest.is_empty()
	if has_saves:
		_menu.add_child(_continue_card(latest))
	var new_game := _menu_button("Nueva partida", "plus", not has_saves,
			func(): _leave_to(NEW_GAME_SCENE))
	_menu.add_child(new_game)
	var load_game := _menu_button("Cargar partida", "save", false, _open_browser)
	load_game.disabled = not has_saves
	_menu.add_child(load_game)
	if not animate:
		return
	var i := 0
	for b in _menu.get_children():
		b.modulate.a = 0.0
		b.scale = Vector2.ONE * 0.92
		var t := b.create_tween().set_parallel()
		t.tween_property(b, "modulate:a", 1.0, 0.45).set_delay(0.55 + 0.09 * i)
		t.tween_property(b, "scale", Vector2.ONE, 0.6).set_delay(0.55 + 0.09 * i) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		i += 1


## Botón grande del menú. El principal (primary) es azul con un brillo que lo cruza; los
## demás, de cristal: blanco translúcido con borde claro.
func _menu_button(text: String, icon_name: String, primary: bool, action: Callable) -> Button:
	var b := UiStyle.button(text, "azul" if primary else "blanco", action, Vector2(0, 108), 36, icon_name)
	if primary:
		_style_primary(b)
	else:
		_style_glass(b)
	_add_press_feedback(b)
	return b


## «Continuar» con lo que se va a cargar: el restaurante, el día y la hora, el dinero.
func _continue_card(meta: Dictionary) -> Button:
	var b := UiStyle.button("", "azul", func(): Game.load_save(meta["ruta"]), Vector2(0, 156))
	_style_primary(b)
	_add_press_feedback(b)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 34
	row.offset_right = -26
	row.add_theme_constant_override("separation", 22)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	texts.add_theme_constant_override("separation", 2)
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(texts)
	var title := UiStyle.label("Continuar", 44, Color.WHITE, 900)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_child(title)
	var name_label := UiStyle.label(meta["nombre"], 23, Color(1, 1, 1, 0.95), 800)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_child(name_label)
	var detail := UiStyle.label("Día %d · %s · %s €" % [meta["dia"], meta["hora"], HUD.format_money(meta["dinero"])],
			21, Color(1, 1, 1, 0.75), 700)
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_child(detail)
	var play := UiStyle.icon_badge("play", Color.WHITE, UiStyle.BLUE_DARK, 84)
	play.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(play)
	return b


## Botón principal: azul con degradado de luz arriba, sombra azulada y un brillo que lo
## cruza cada pocos segundos (con el mismo shader que el título).
func _style_primary(b: Button) -> void:
	var normal := UiStyle.box(UiStyle.BLUE, 36, 30, false)
	normal.border_color = Color(1, 1, 1, 0.35)
	normal.border_width_top = 2
	normal.shadow_color = Color(UiStyle.BLUE_DARK, 0.4)
	normal.shadow_size = 26
	normal.shadow_offset = Vector2(0, 10)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = UiStyle.BLUE.lightened(0.06)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = UiStyle.BLUE_DARK
	pressed.shadow_size = 12
	for state in ["normal", "focus"]:
		b.add_theme_stylebox_override(state, normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("hover_pressed", pressed)
	# Máscara redondeada para los brillos: se recorta aquí y no en el botón, para que la
	# sombra del botón no quede cortada en un rectángulo.
	var mask := Panel.new()
	mask.set_anchors_preset(Control.PRESET_FULL_RECT)
	mask.add_theme_stylebox_override("panel", UiStyle.box(Color.WHITE, 36, 0))
	mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(mask)
	b.move_child(mask, 0)
	var sheen := TextureRect.new()  # luz de arriba que se apaga hacia abajo: da volumen
	var gradient := GradientTexture2D.new()
	gradient.gradient = Gradient.new()
	gradient.gradient.set_color(0, Color(1, 1, 1, 0.2))
	gradient.gradient.set_color(1, Color(1, 1, 1, 0.0))
	gradient.fill_from = Vector2(0, 0)
	gradient.fill_to = Vector2(0, 0.7)
	gradient.width = 8
	gradient.height = 64
	sheen.texture = gradient
	sheen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sheen.stretch_mode = TextureRect.STRETCH_SCALE
	sheen.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mask.add_child(sheen)
	var shine := ColorRect.new()
	shine.set_anchors_preset(Control.PRESET_FULL_RECT)
	shine.color = Color(1, 1, 1, 0.0)
	shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = GameLogo.SHINE_SHADER.replace("COLOR.rgb = mix(COLOR.rgb, vec3(1.0), band * strength);",
			"COLOR = vec4(1.0, 1.0, 1.0, band * strength);")
	mat.set_shader_parameter("progress", -1.0)
	mat.set_shader_parameter("strength", 0.28)
	mat.set_shader_parameter("slant", 0.6)
	shine.material = mat
	shine.resized.connect(func(): mat.set_shader_parameter("width_px", maxf(shine.size.x, 1.0)))
	mask.add_child(shine)
	var t := shine.create_tween().set_loops()
	t.tween_interval(2.2)
	t.tween_property(mat, "shader_parameter/progress", 1.3, 1.0).from(-0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_interval(2.5)


## Botón de cristal: blanco translúcido, borde blanco y sombra muy suave.
func _style_glass(b: Button) -> void:
	var normal := UiStyle.box(Color(1, 1, 1, 0.72), 36, 30, false, Color(1, 1, 1, 0.95), 2)
	normal.shadow_color = Color(0.2, 0.32, 0.5, 0.12)
	normal.shadow_size = 22
	normal.shadow_offset = Vector2(0, 8)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(1, 1, 1, 0.9)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(1, 1, 1, 0.98)
	pressed.shadow_size = 10
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(1, 1, 1, 0.35)
	disabled.border_color = Color(1, 1, 1, 0.5)
	disabled.shadow_size = 0
	for state in ["normal", "focus"]:
		b.add_theme_stylebox_override(state, normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("hover_pressed", pressed)
	b.add_theme_stylebox_override("disabled", disabled)
	b.add_theme_color_override("font_disabled_color", Color(UiStyle.NAVY, 0.35))
	b.add_theme_color_override("icon_disabled_color", Color(UiStyle.NAVY, 0.35))


## Al tocar, el botón se hunde un poco y vuelve con rebote, como en un juego de móvil.
func _add_press_feedback(b: Button) -> void:
	b.resized.connect(func(): b.pivot_offset = b.size / 2.0)
	b.button_down.connect(func():
		b.create_tween().tween_property(b, "scale", Vector2.ONE * 0.96, 0.08).set_ease(Tween.EASE_OUT))
	b.button_up.connect(func():
		b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))


## Funde a blanco y cambia de pantalla.
func _leave_to(scene: String) -> void:
	var veil := ColorRect.new()
	veil.color = Color(1, 1, 1, 0)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(veil)
	var t := veil.create_tween()
	t.tween_property(veil, "color:a", 1.0, 0.22)
	t.tween_callback(func(): get_tree().change_scene_to_file(scene))


func _open_browser() -> void:
	if is_instance_valid(_browser):
		return
	_browser = SaveBrowser.new()
	add_child(_browser)
