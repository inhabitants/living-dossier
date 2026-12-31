#!/usr/bin/env node
// Living Dossier: vocabulary check for CONTRIBUTING rule 2.
// Scans skills/, templates/ and pack/SKILL.md for diagnos*, detect*, predict*,
// treat* and prescrib* (case-insensitive). A matching line is allowed only when
// scripts/vocabulary-allowlist.txt lists that path and the exact line.
// Zero dependencies. Node 18+. Runs locally and sends nothing anywhere.
// Typical runtime is well under a second.
//
//   node scripts/check-vocabulary.mjs
//
// Exit 0 when every match is allowlisted, 1 when a match is not, 2 on a read error.

import { readFileSync, readdirSync, statSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const ALLOWLIST = path.join(ROOT, 'scripts', 'vocabulary-allowlist.txt');
const ROOTS = ['skills', 'templates', 'pack/SKILL.md'];
const PATTERN = /diagnos|detect|predict|treat|prescrib/i;

const walk = (rel) => {
  const abs = path.join(ROOT, rel);
  const st = statSync(abs);
  if (st.isDirectory()) {
    return readdirSync(abs).sort().flatMap((name) => walk(path.posix.join(rel, name)));
  }
  return [rel];
};

const allow = new Set();
let allowText;
try {
  allowText = readFileSync(ALLOWLIST, 'utf8');
} catch (err) {
  console.error(`cannot read scripts/vocabulary-allowlist.txt: ${err.message}`);
  process.exit(2);
}
for (const raw of allowText.split(/\r?\n/)) {
  const line = raw.trim();
  if (!line || line.startsWith('#')) continue;
  const tab = line.indexOf('\t');
  if (tab === -1) {
    console.error(`allowlist entry needs a tab between path and line: ${line}`);
    process.exit(2);
  }
  const rel = line.slice(0, tab).trim();
  const text = line.slice(tab + 1).replace(/\t.*$/, '');
  allow.add(`${rel}\n${text}`);
}

const files = ROOTS.flatMap(walk);
const bad = [];
let allowed = 0;
for (const rel of files) {
  const text = readFileSync(path.join(ROOT, rel), 'utf8');
  const lines = text.split(/\r?\n/);
  for (let i = 0; i < lines.length; i++) {
    if (!PATTERN.test(lines[i])) continue;
    const key = `${rel}\n${lines[i]}`;
    if (allow.has(key)) {
      allowed++;
      continue;
    }
    bad.push(`${rel}:${i + 1}: ${lines[i].trim()}`);
  }
}

if (bad.length) {
  console.error(`vocabulary check failed: ${bad.length} line(s) not in scripts/vocabulary-allowlist.txt`);
  for (const row of bad) console.error(row);
  process.exit(1);
}
console.log(`vocabulary check passed: ${allowed} allowlisted match(es) in ${files.length} file(s)`);
