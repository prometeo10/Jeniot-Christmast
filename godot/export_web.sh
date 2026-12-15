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
ls -la "$OUT"
