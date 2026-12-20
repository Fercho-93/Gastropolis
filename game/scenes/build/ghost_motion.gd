class_name GhostMotion
extends RefCounted
## Cómo se mueve el fantasma del modo construir (lógica pura, probada sin pantalla): en
## vez de saltar de casilla en casilla, se desliza hasta ella, gira suave, flota un poco
## (más mientras se lleva con el dedo), aparece con un pequeño rebote y tiembla si no cabe.

## Qué parte de lo que le falta recorre por segundo (más alto = más rápido).
const FOLLOW := 18.0
const TURN := 16.0
const HOVER_SPEED := 10.0
## Altura a la que flota (metros) y cuánto más alto va mientras se lleva con el dedo.
const HOVER := 0.12
const CARRY_LIFT := 1.6
## Balanceo suave arriba y abajo (metros y velocidad).
const BOB := 0.025
const BOB_SPEED := 3.2
## Aparición: crece desde este tamaño hasta el normal en POP_TIME segundos, pasándose un poco.
const POP_FROM := 0.6
const POP_TIME := 0.3
## Temblor de «no cabe»: amplitud (metros), rapidez y cuánto dura (se apaga en 1/SHAKE_FADE s).
const SHAKE := 0.07
const SHAKE_SPEED := 55.0
const SHAKE_FADE := 3.0


## Cuánto de lo que falta se recorre en `delta` segundos a la velocidad `rate` (no depende
## de los fotogramas por segundo: dos pasos de 1/60 s llegan igual que uno de 1/30 s).
static func approach(rate: float, delta: float) -> float:
	return 1.0 - exp(-delta * rate)


## Tamaño del fantasma `age` segundos después de salir.
static func pop_scale(age: float) -> float:
	var t := clampf(age / POP_TIME, 0.0, 1.0)
	var c := 1.70158
	var back := 1.0 + (c + 1.0) * pow(t - 1.0, 3.0) + c * pow(t - 1.0, 2.0)
	return lerpf(POP_FROM, 1.0, back)


## Altura a la que quiere estar (sin el balanceo).
static func hover_target(carrying: bool) -> float:
	return HOVER * (CARRY_LIFT if carrying else 1.0)


## Desplazamiento del temblor con fuerza `shake` (1 = recién fallado, 0 = quieto).
static func wobble(shake: float, time: float) -> float:
	return sin(time * SHAKE_SPEED) * SHAKE * shake
