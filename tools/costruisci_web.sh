#!/bin/bash
# Esporta il gioco (Godot web) in build/web con la pagina, i ponti JavaScript, le immagini e i font.
# Uso: tools/costruisci_web.sh [comando godot]
set -e
cd "$(dirname "$0")/.."
GODOT=${1:-godot}
rm -rf build/web
mkdir -p build/web/img build/web/font
$GODOT --headless --path . --import >/dev/null 2>&1 || true
$GODOT --headless --path . --export-release "Web" build/web/index.html
test -f build/web/index.pck
cp -r web/js build/web/
cp assets/img/copertina.webp assets/img/icona.webp build/web/img/
cp assets/font/Cinzel-Bold.ttf assets/font/AlegreyaSans-Regular.ttf build/web/font/
# numero di versione (data e ora) per non far usare al browser i file vecchi
V=$(date -u +%Y%m%d%H%M)
sed -i "s/__VERSIONE__/$V/g" build/web/index.html
touch build/web/.nojekyll
echo "Pronto in build/web"
