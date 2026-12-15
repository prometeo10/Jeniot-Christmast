import { makeArt, fromPng, PNG_PEOPLE } from '../art.js';

export default class BootScene extends Phaser.Scene {
  constructor() { super('boot'); }

  preload() {
    // i personaggi disegnati dal progetto grafico (PNG 12x16 e affini)
    for (const file of new Set(Object.values(PNG_PEOPLE))) this.load.image(`png_${file}`, `assets/canto1/sprites/${file}.png`);
  }

  create() {
    // prima i PNG del progetto grafico: makeArt non sovrascrive le texture che esistono già
    for (const [id, file] of Object.entries(PNG_PEOPLE)) {
      if (!this.textures.exists(`png_${file}`)) continue;
      const tall = file === 'sibilla_voce_della_piazza';
      if (id === 'tu' || id === 'tu_f') {
        const f = id === 'tu_f' ? '_f' : '';
        fromPng(this, `png_${file}`, `hero${f}`, 4);
        fromPng(this, `png_${file}`, `heroBig${f}`, 12);
        continue;
      }
      fromPng(this, `png_${file}`, `col_${id}`, tall ? 2 : 4);
      fromPng(this, `png_${file}`, `boss_${id}`, tall ? 3 : 7);
      fromPng(this, `png_${file}`, `big_${id}`, tall ? 4 : 12);
    }
    makeArt(this);
    this.scene.start('title');
  }
}
