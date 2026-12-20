# Sonidos del juego

Los archivos de `game/audio/sonidos/` se generaron con **ElevenLabs** (música: modelo
*Eleven Music v2.5*; ambientes y efectos: *Text to Sound v3*) y se prepararon con
`preparar_elevenlabs.py` (bucle sin corte en la música, silencio inicial fuera en los efectos
y niveles igualados). El volumen final de cada uno se ajusta en `game/data/audio.json`.

Para cambiar un sonido: generar el nuevo, descargarlo como `<nombre>.mp3` en una carpeta y
ejecutar `python3 tools/sonidos/preparar_elevenlabs.py <carpeta>` (prepara todos los de la
lista del script, así que la carpeta debe tenerlos todos; o comentar los que no cambian).

| Archivo | Duración | Descripción usada |
|---|---|---|
| `musica_planificar` | 90 s | Gentle, warm instrumental café music: soft felt piano melody, light acoustic guitar, warm upright bass, very soft brushed drums, relaxed 75 BPM, melodic and calm, seamless loop, no vocals |
| `musica_servicio` | 90 s | Soft melodic bossa nova, 92 BPM, instrumental, calm and warm |
| `ambiente_sala` | 30 s, bucle | Soft, calm ambience of a small cozy restaurant dining room: gentle quiet murmur of conversations, occasional soft clink of cutlery and glasses, no music |
| `ambiente_cocina` | 30 s, bucle | Gentle restaurant kitchen ambience heard from a distance: soft sizzling, quiet chopping, occasional soft clatter of pots, no hiss |
| `ambiente_calle` | 30 s, bucle | Very soft, peaceful quiet town street on a sunny day: distant gentle traffic, a few birds, faint footsteps, no wind noise, no hiss |
| `clic` | 0,5 s | Soft mobile game UI button tap: short warm wooden pop click |
| `colocar` | 0,8 s | Small wooden furniture gently placed on a floor, soft thunk |
| `quitar` | 0,6 s | Soft quick whoosh of an object being picked up |
| `error` | 0,6 s | Two soft muted low wooden taps, friendly «not allowed» |
| `cobro` | 1,2 s | Soft cash register ding with a few coins |
| `puerta` | 1,5 s | Small brass shop door bell gently jingling |
| `plato_listo` | 1,2 s | Single gentle tap on a kitchen service bell |
| `plato_roto` | 1,2 s | Ceramic plate breaking on a tiled floor, not too loud |
| `quemado` | 1,5 s | Short sizzle of food burning in a pan that fades out |
