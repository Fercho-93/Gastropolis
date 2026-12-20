class_name PerfSampler
extends RefCounted
## Junta muestras de rendimiento (una por fotograma) durante una medición y da la media, la
## peor y la mejor de cada dato. Lógica pura: el medidor (PerfMeter) le pasa los números de
## Performance y así se prueba sin pantalla.

## Datos que se miden: clave -> [nombre, unidad, ¿es mejor alto?]
const FIELDS := {
	"fps": ["Imágenes por segundo", "", true],
	"ms": ["Tiempo por imagen", "ms", false],
	"llamadas": ["Llamadas de dibujo", "", false],
	"objetos": ["Objetos dibujados", "", false],
	"triangulos": ["Triángulos", "", false],
}

## Segundos que dura una medición.
var duration := 10.0
var elapsed := 0.0
var _sum := {}
var _min := {}
var _max := {}
var _count := 0


func _init(seconds: float = 10.0) -> void:
	duration = seconds


## Añade un fotograma de `delta` segundos con sus datos (claves de FIELDS).
func add(delta: float, sample: Dictionary) -> void:
	if done():
		return
	elapsed += delta
	_count += 1
	for k in FIELDS:
		var v := float(sample.get(k, 0.0))
		_sum[k] = float(_sum.get(k, 0.0)) + v
		_min[k] = minf(float(_min.get(k, v)), v)
		_max[k] = maxf(float(_max.get(k, v)), v)


func done() -> bool:
	return elapsed >= duration


func count() -> int:
	return _count


## { clave: { "media", "peor", "mejor" } }. «Peor» es el mínimo en fps y el máximo en lo demás.
func summary() -> Dictionary:
	var out := {}
	if _count == 0:
		return out
	for k in FIELDS:
		var high_is_good: bool = FIELDS[k][2]
		out[k] = {
			"media": float(_sum[k]) / _count,
			"peor": float(_min[k]) if high_is_good else float(_max[k]),
			"mejor": float(_max[k]) if high_is_good else float(_min[k]),
		}
	return out


## El resumen en líneas de texto para el menú de pruebas.
func summary_lines() -> Array[String]:
	var lines: Array[String] = []
	var s := summary()
	if s.is_empty():
		return lines
	lines.append("Medición de %.0f s (%d imágenes):" % [elapsed, _count])
	for k in FIELDS:
		var unit: String = FIELDS[k][1]
		var fmt := "%.1f" if k == "ms" else "%.0f"
		lines.append(("  %s: media " + fmt + "%s, peor " + fmt + "%s, mejor " + fmt + "%s") % [
				FIELDS[k][0], s[k]["media"], unit, s[k]["peor"], unit, s[k]["mejor"], unit])
	return lines
