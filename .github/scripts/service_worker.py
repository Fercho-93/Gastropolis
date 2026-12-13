#!/usr/bin/env python3
"""Corrige el service worker que genera Godot para la web.

El de Godot sirve la página (index.html) desde su caché en cuanto la tiene entera: la app
instalada en el móvil se quedaba para siempre en la versión de la primera vez, aunque la web
ya tuviera otra. Con este parche:
  - la página se pide siempre a internet (sin caché) y solo si no hay conexión se usa lo
    guardado, así cada publicación se ve al abrir la app;
  - el service worker nuevo toma el control al momento, sin esperar a cerrar la app.

Uso: service_worker.py <archivo .service.worker.js>
"""
import sys

path = sys.argv[1]
code = open(path, encoding="utf-8").read()

def replace_once(old: str, new: str) -> None:
    global code
    if code.count(old) != 1:
        sys.exit(f"service_worker.py: no se encuentra en {path}: {old!r}")
    code = code.replace(old, new)

replace_once(
    "self.addEventListener('install', (event) => {\n",
    "self.addEventListener('install', (event) => {\n\tself.skipWaiting();\n",
)
replace_once(
    "\t).then(function () {\n",
    "\t).then(() => self.clients.claim()).then(function () {\n",
)
replace_once(
    "\t\tif (isNavigate || isCacheable) {\n",
    """\t\tif (isNavigate) {
\t\t\t// Parche de Gastrópolis: la página, siempre de internet (y la guardada sin conexión).
\t\t\tevent.respondWith((async () => {
\t\t\t\tconst cache = await caches.open(CACHE_NAME);
\t\t\t\ttry {
\t\t\t\t\tlet response = await fetch(event.request, { cache: 'no-store' });
\t\t\t\t\tif (ENSURE_CROSSORIGIN_ISOLATION_HEADERS) {
\t\t\t\t\t\tresponse = ensureCrossOriginIsolationHeaders(response);
\t\t\t\t\t}
\t\t\t\t\tif (response.ok) {
\t\t\t\t\t\tcache.put(event.request, response.clone());
\t\t\t\t\t}
\t\t\t\t\treturn response;
\t\t\t\t} catch (e) {
\t\t\t\t\tconst cached = await cache.match(event.request);
\t\t\t\t\treturn cached != null ? ensureCrossOriginIsolationHeaders(cached) : caches.match(OFFLINE_URL);
\t\t\t\t}
\t\t\t})());
\t\t\treturn;
\t\t}
\t\tif (isNavigate || isCacheable) {
""",
)
open(path, "w", encoding="utf-8").write(code)
print(f"service worker corregido: {path}")
