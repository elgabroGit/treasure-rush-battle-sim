// Importa carte e illustrazioni dal companion.
// Uso: node tools/import_cards.mjs <cartella treasure-rush-companion>
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const src = process.argv[2];
if (!src) { console.error('Uso: node tools/import_cards.mjs <cartella companion>'); process.exit(1); }
const root = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const raw = JSON.parse(fs.readFileSync(path.join(src, 'cards-data.json'), 'utf8')).mostro;
const artDir = path.join(src, 'public', 'cards', 'mostro');
const art = new Map(fs.readdirSync(artDir).map(f => [path.parse(f).name.toUpperCase(), f]));
const out = {};
for (const [id, c] of Object.entries(raw)) {
  const file = art.get(id);
  if (!file) console.warn('Illustrazione mancante:', id);
  else fs.copyFileSync(path.join(artDir, file), path.join(root, 'assets', 'cards', id + '.webp'));
  out[id] = {
    nome: c.nome, colore: id.split('_')[1],
    costo: parseInt(c.costo) || 0, valore: parseInt(c.valore) || 0,
    effetto: c.effetto || '', note: c.note || '', keywords: c.keywords || [], rarita: c.rarita || '',
  };
}
fs.writeFileSync(path.join(root, 'data', 'cards.json'), JSON.stringify(out, null, 1));
console.log(Object.keys(out).length, 'carte importate');
