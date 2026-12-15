import { makeArt } from '../art.js';

export default class BootScene extends Phaser.Scene {
  constructor() { super('boot'); }
  create() {
    makeArt(this);
    this.scene.start('title');
  }
}
