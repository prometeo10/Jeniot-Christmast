#!/bin/sh
# Esporta il gioco per il web: motore + gioco in godot-web/, e i due pacchetti audio
# che il gioco scarica dopo l'avvio (prima audio_caduta.pck, poi audio.pck).
# Uso: GODOT=/percorso/godot ./export_web.sh   (Godot 4.5.1 con i modelli di esportazione web)
set -e
cd "$(dirname "$0")"
GODOT="${GODOT:-godot}"
OUT="$(cd .. && pwd)/godot-web"
rm -rf "$OUT" && mkdir -p "$OUT"
"$GODOT" --headless --import
"$GODOT" --headless --export-release "Web" "$OUT/index.html"
"$GODOT" --headless --export-pack "AudioCaduta" "$OUT/audio_caduta.pck"
"$GODOT" --headless --export-pack "Audio" "$OUT/audio.pck"
# la pagina d'attesa si porta dietro Stella e font: la cartella si può servire da sola
mkdir -p "$OUT/shell"
cp fonts/cinzel-latin-700-normal.woff2 fonts/inter-latin-400-italic.woff2 fonts/eb-garamond-latin-400-normal.woff2 assets/stella_caduta.png web/avviso_sfondo_780x1688.png "$OUT/shell/"
ls -la "$OUT"
