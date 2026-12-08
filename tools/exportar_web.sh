#!/bin/sh
# Exporta PULSO ESTELAR para navegador (HTML5) usando el preset "Web" (sin hilos:
# funciona en itch.io y en cualquier hosting estático sin cabeceras especiales).
# Requiere tener instaladas las plantillas de exportación de tu versión de Godot
# (Editor > Administrar plantillas de exportación > Descargar e instalar).
#
# Uso:  sh tools/exportar_web.sh            (o GODOT=/ruta/a/godot sh tools/exportar_web.sh)
set -e
GODOT="${GODOT:-godot}"
cd "$(dirname "$0")/.."
mkdir -p export/web
"$GODOT" --headless --path . --export-release "Web" export/web/index.html
echo
echo "Listo: export/web/index.html"
echo "Probalo localmente con:  cd export/web && python3 -m http.server 8000"
echo "y abrí http://localhost:8000 en el navegador."
echo "Para itch.io: comprimí el CONTENIDO de export/web en un .zip y subilo como juego HTML."
