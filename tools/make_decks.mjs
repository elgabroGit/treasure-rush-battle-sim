// Genera i mazzi PROVVISORI (le liste ufficiali non sono nel companion). Uso: node tools/make_decks.mjs
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
const data = path.join(path.dirname(fileURLToPath(import.meta.url)), '..', 'data');
const cards = JSON.parse(fs.readFileSync(path.join(data, 'cards.json'), 'utf8'));
const defs = {
  'Zanne della Tempesta (BLU)': ['BLUE', { 1: 2, 2: 1, 4: 1, 6: 1, 7: 2, 8: 2, 11: 1, 12: 2, 13: 2, 14: 1, 15: 1, 16: 1, 17: 1, 19: 1, 21: 2, 22: 2, 32: 1, 34: 1 }],
  'Cuore del Vuoto (ROSSO)': ['RED', { 1: 1, 3: 1, 4: 1, 5: 2, 6: 1, 8: 1, 12: 2, 13: 2, 14: 1, 15: 1, 17: 1, 18: 1, 19: 1, 20: 1, 21: 1, 22: 2, 23: 2, 24: 1, 25: 1, 27: 1 }],
  'Bosco Infinito (VERDE)': ['GREEN', { 1: 2, 2: 1, 3: 1, 5: 2, 7: 2, 9: 1, 12: 2, 14: 1, 15: 1, 16: 1, 18: 1, 21: 2, 23: 1, 24: 1, 25: 2, 27: 1, 28: 1, 33: 1, 34: 1 }],
};
// Misto: serve a provare il gioco senza che il colore decida tutto.
const MISTO = '02_BLUE 08_BLUE 12_BLUE 13_BLUE 19_BLUE 21_BLUE 22_BLUE 32_BLUE 03_RED 08_RED 12_RED 13_RED 21_RED 22_RED 25_RED 27_RED 01_GREEN 03_GREEN 05_GREEN 12_GREEN 18_GREEN 21_GREEN 24_GREEN 25_GREEN 34_GREEN'.split(' ');
const out = { 'Compagnia Mista (prova)': MISTO };
if (MISTO.length !== 25 || MISTO.some(id => !cards[id])) throw new Error('Misto');
for (const [name, [col, list]] of Object.entries(defs)) {
  out[name] = Object.entries(list).flatMap(([n, q]) => Array(q).fill(String(n).padStart(2, '0') + '_' + col));
  if (out[name].length !== 25 || out[name].some(id => !cards[id])) throw new Error(`${name}: ${out[name].length} carte`);
}
fs.writeFileSync(path.join(data, 'decks.json'), JSON.stringify(out, null, 1));
console.log('ok');
