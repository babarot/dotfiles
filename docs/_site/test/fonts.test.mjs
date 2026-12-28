import assert from 'node:assert/strict';
import { test } from 'node:test';
import { facesOf, preload, waitForFont } from '../src/integrations/fonts/preload.mjs';

const face = (family, file, range) =>
  `@font-face{font-family:'${family}';font-display:swap;src:url(./${file}.woff2) format('woff2');unicode-range:${range}}`;
const css = [
  face('Geist Variable', 'geist', 'U+0000-00FF'),
  face('Geist Mono Variable', 'mono', 'U+0000-00FF'),
  face('Noto Sans JP Variable', 'noto-kana', 'U+30??'),
  face('Noto Sans JP Variable', 'noto-kanji', 'U+4E00,U+8A2D'),
].join('');
const page = (lang, body) => `<html lang="${lang}"><head></head><body>${body}</body></html>`;
const loaded = (html) => Array.from(html.matchAll(/rel="preload"[^>]*href="\.\/([^"]*)\.woff2"/g), (m) => m[1]);

test('facesOf reads the files and their characters', () => {
  assert.deepEqual(facesOf(css).map((f) => f.ranges), [
    [[0, 0xff]], [[0, 0xff]], [[0x3000, 0x30ff]], [[0x4e00, 0x4e00], [0x8a2d, 0x8a2d]],
  ]);
});

test('preload takes the files the text of the page needs', () => {
  const faces = facesOf(css);
  assert.deepEqual(loaded(preload(page('en', 'text'), faces)), ['geist', 'mono']);
  assert.deepEqual(loaded(preload(page('ja', 'a設'), faces)), ['mono', 'noto-kanji']);
  assert.deepEqual(loaded(preload(page('ja', 'カ<pre class="mermaid">a</pre>'), faces)), ['geist', 'mono', 'noto-kana']);
});

test('the page is hidden until its fonts are there, and shown again', () => {
  const out = preload(page('en', 'text'), facesOf(css));
  assert.equal(out.match(/fontsPending=''/g)?.length, 1);
  assert.equal(out.match(/delete document/g)?.length, 2);
  assert.doesNotMatch(waitForFont(css), /swap/);
});
