// Lists every remaining stub (Todo.todo "<Module.fn> (rung X)") grouped by PLAN.md rung, so
// progress is measurable: `npm run plan:stubs`. Exit code 0 always; CI prints the count.
import { readFileSync, readdirSync, statSync } from 'node:fs';
import { join, relative } from 'node:path';

const root = new URL('..', import.meta.url).pathname;
const files = [];
const walk = (d) => {
  for (const f of readdirSync(d)) {
    const p = join(d, f);
    if (statSync(p).isDirectory()) walk(p);
    else if (p.endsWith('.ml')) files.push(p);
  }
};
walk(join(root, 'lib'));
const byRung = new Map();
const re = /todo\s+(?:\("[^"]*"\s*\^\s*)?(?:f\s*\^\s*)?"([^"]*?)\(rung ([\d.]+)\)"|todo\s+"([^"]+)"/g;
for (const file of files) {
  const src = readFileSync(file, 'utf8');
  for (const line of src.split('\n')) {
    const m = line.match(/\(rung ([\d.]+)\)/);
    if (!m || !/todo/i.test(line)) continue;
    const rung = m[1];
    const name = (line.match(/"([^"(]+?)\s*\(rung/) ?? [])[1] ?? line.trim();
    if (!byRung.has(rung)) byRung.set(rung, []);
    byRung.get(rung).push(`${name.trim()}  ${relative(root, file)}`);
  }
}
void re;
let total = 0;
for (const rung of [...byRung.keys()].sort((a, b) => a.localeCompare(b, undefined, { numeric: true }))) {
  console.log(`rung ${rung}`);
  for (const s of byRung.get(rung)) console.log(`  ${s}`);
  total += byRung.get(rung).length;
}
console.log(`${total} stub(s)`);
