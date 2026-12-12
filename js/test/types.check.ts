// Compile-only usage of the public types (npm run test:types).
import type { Class, Race } from '../everforge.d.ts';
import { classes, iconUrl, klass, races } from '../everforge.js';

const all: readonly Class[] = classes();
const r: readonly Race[] = races();
const paladin = klass('paladin');
const url: string | null = paladin ? iconUrl(paladin.icon, { size: 'small' }) : null;
void all;
void r;
void url;
