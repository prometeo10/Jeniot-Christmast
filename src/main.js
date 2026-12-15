import { W, H } from './ui.js';
import BootScene from './scenes/BootScene.js';
import TitleScene from './scenes/TitleScene.js';
import StoryScene from './scenes/StoryScene.js';
import PlayScene from './scenes/PlayScene.js';
import ResultScene from './scenes/ResultScene.js';
import EndingScene from './scenes/EndingScene.js';
import ExploreScene from './scenes/ExploreScene.js';
import ChooseScene from './scenes/ChooseScene.js';

// Aspetta i font prima di creare il gioco, così i testi nascono con il carattere giusto.
await Promise.race([
  Promise.all(['700 20px Cinzel', '600 20px Cinzel', '400 20px Inter', '600 20px Inter', 'italic 400 20px Inter'].map(f => document.fonts.load(f))),
  new Promise(r => setTimeout(r, 2500)),
]).catch(() => {});

const game = new Phaser.Game({
  type: Phaser.AUTO,
  parent: 'game',
  width: W,
  height: H,
  backgroundColor: '#05080f',
  pixelArt: true,
  scale: { mode: Phaser.Scale.FIT, autoCenter: Phaser.Scale.CENTER_BOTH },
  input: { activePointers: 2 },
  scene: [BootScene, TitleScene, ChooseScene, StoryScene, ExploreScene, PlayScene, ResultScene, EndingScene],
});

// Hook per i test automatici (?test nell'URL).
if (new URLSearchParams(location.search).has('test')) window.game = game;
