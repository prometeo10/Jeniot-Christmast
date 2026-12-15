# Jeniot Christmas

Videogioco natalizio web per i colleghi di Jeniot. Gira nel browser (anche su iPad e telefono).

Le skill di sviluppo giochi in `.claude/skills/` vengono da
[awesome-gamedev-agent-skills](https://github.com/gamedev-skills/awesome-gamedev-agent-skills) (Apache-2.0).

## Giocare

Apri `index.html` da un server statico (o la pagina GitHub Pages del repo). Nessuna build necessaria.

Comandi: trascina (touch) o frecce/WASD per muoverti, E/Spazio per parlare, Q o i ritratti in basso per cambiare guida, I/Tab/Esc per il Diario.

- `src/story.js`: storia, capitoli e colleghi (il contenuto si modifica qui)
- `src/maps.js`: mappe esplorabili, dialoghi, oggetti del dono, duelli a fasi
- `src/party.js`: la Compagnia (doni in esplorazione e stili di duello), livelli, esperienza
- `src/state.js`, `src/save.js`: stato del viaggio e tre slot di salvataggio
- `src/diary.js`, `src/dialogue.js`: Diario e dialoghi a scelta
- `src/art.js`: pixel art disegnata nel codice
- `src/audio.js`: musica e suoni sintetizzati
- `src/scenes/`: titolo, storia a fumetti, gioco, risultati, titoli di coda
- `vendor/phaser.min.js`: Phaser 4.3.0 (licenza MIT)
- `hd2d/`: prova HD-2D della Cittadella (three.js r187 in `vendor/three/`, licenza MIT)
- `src/scenes/Canto1Scene.js` + `src/world3d.js`: il Canto I in HD-2D dentro il gioco (diorama three.js sotto l'interfaccia Phaser); dati in `src/levels/cittadella.js`, grafica in `assets/canto1/`. Senza WebGL si gioca la versione 2D.
- `godot/`: prova Godot 4.5 della Cittadella (sorgente); `godot-web/`: la sua esportazione web, aperta da `/godot-web/`.
