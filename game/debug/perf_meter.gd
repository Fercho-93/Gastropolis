class_name PerfMeter
extends PanelContainer
## Medidor de rendimiento del menú de pruebas: imágenes por segundo, tiempo por imagen,
## llamadas de dibujo, objetos y triángulos de este aparato, y con qué ajustes se está
## dibujando de verdad (para saber si se aplican los de móvil). Se ve en una esquina mientras
## se juega y puede medir unos segundos para comparar antes y después de un cambio.

## Veces por segundo que se refresca el texto (refrescarlo en cada imagen también cuesta).
const REFRESH := 4.0

var _label: Label
var _wait := 0.0
var _sampler: PerfSampler
## Resultado de la última medición (líneas de texto).
var last_result: Array[String] = []
## Se avisa al terminar una medición, con su resumen.
signal measured(lines: Array[String])


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", UiStyle.box(Color(0.1, 0.14, 0.22, 0.78), 10, 10))
	_label = UiStyle.label("", 16, Color.WHITE, 700)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	# Arriba a la derecha, por debajo de las píldoras de dinero, reputación y gestor.
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 12)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	offset_top = 140


func _process(delta: float) -> void:
	var sample := current()
	if _sampler != null:
		_sampler.add(delta, sample)
		if _sampler.done():
			last_result = _sampler.summary_lines()
			_sampler = null
			measured.emit(last_result)
	if not visible:
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 1.0 / REFRESH
	var lines: Array[String] = [
		"%.0f fps · %.1f ms" % [sample["fps"], sample["ms"]],
		"%d llamadas · %d objetos" % [sample["llamadas"], sample["objetos"]],
		"%s triángulos · %.0f MB vídeo" % [_thousands(int(sample["triangulos"])), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0],
	]
	if _sampler != null:
		lines.append("Midiendo… %.0f s" % maxf(0.0, _sampler.duration - _sampler.elapsed))
	_label.text = "\n".join(lines)


## Los datos de esta imagen.
static func current() -> Dictionary:
	var fps := Performance.get_monitor(Performance.TIME_FPS)
	return {
		"fps": fps,
		"ms": 1000.0 / fps if fps > 0.0 else 0.0,
		"llamadas": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"objetos": Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		"triangulos": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
	}


## Empieza a medir durante `seconds` segundos (si ya medía, vuelve a empezar).
func start_measuring(seconds: float = 10.0) -> void:
	_sampler = PerfSampler.new(seconds)


func is_measuring() -> bool:
	return _sampler != null


## Con qué aparato y ajustes se dibuja: lo que hace falta para saber si el móvil usa los
## ajustes pensados para él.
func device_lines() -> Array[String]:
	var kind := "ordenador"
	if OS.has_feature("web_ios"):
		kind = "navegador de iPhone/iPad"
	elif OS.has_feature("web_android"):
		kind = "navegador de Android"
	elif OS.has_feature("web"):
		kind = "navegador de ordenador"
	elif OS.has_feature("mobile"):
		kind = "móvil (app)"
	var vp := get_viewport()
	var shadow_key := "rendering/lights_and_shadows/directional_shadow/size"
	var lines: Array[String] = [
		"Aparato: %s (%s)" % [kind, OS.get_name()],
		"Gráfica: %s · %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor()],
		"Ventana: %d×%d px · escala de pantalla %.1f" % [DisplayServer.window_get_size().x, DisplayServer.window_get_size().y, DisplayServer.screen_get_scale()],
		"Resolución 3D: %.0f %% · antialiasing MSAA %s" % [vp.scaling_3d_scale * 100.0, ["no", "2x", "4x", "8x"][clampi(int(vp.msaa_3d), 0, 3)]],
		"Sombras del sol: %d px (ajuste de móvil: %s)" % [int(ProjectSettings.get_setting_with_override(shadow_key)),
				"sí" if int(ProjectSettings.get_setting_with_override(shadow_key)) == int(ProjectSettings.get_setting(shadow_key + ".mobile", -1)) else "no"],
	]
	return lines


static func _thousands(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out
