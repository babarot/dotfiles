import assert from 'node:assert/strict';
import path from 'node:path';
import { test } from 'node:test';
import { pathToFileURL } from 'node:url';
import { markdownToHtml } from 'satteri';
import { repoRoot } from '../src/lib/pages.mjs';
import alerts from '../src/plugins/alerts.mjs';
import links, { rewriteLink } from '../src/plugins/links.mjs';
import tables from '../src/plugins/tables.mjs';

const html = (source, plugin, file = 'docs/concepts/shell.md') =>
  markdownToHtml(source, { mdastPlugins: [plugin], fileURL: pathToFileURL(path.join(repoRoot, file)) }).html;

test('rewriteLink sends a link to its page, or to the file on GitHub', () => {
  const to = (url, locale = '') => rewriteLink(url, 'docs/concepts', locale, '/dotfiles');
  const github = 'https://github.com/babarot/dotfiles';
  assert.equal(to('./modules.md'), '/dotfiles/concepts/modules/');
  assert.equal(to('./modules.md#myenv', 'ja'), '/dotfiles/ja/concepts/modules/#myenv');
  assert.equal(to('../README.md'), '/dotfiles/all-docs/');
  assert.equal(to('../../flake.nix'), `${github}/blob/main/flake.nix`);
  assert.equal(to('../../nix/'), `${github}/tree/main/nix`);
  for (const kept of ['https://example.com/x.md', '#here', '/x', './no-such-file.md', '../../../outside.md']) {
    assert.equal(to(kept), kept);
  }
});

test('links drops the title and rewrites the links under it', () => {
  const out = html('# Title\n\n[m](./modules.md)\n\n![i](../../flake.nix)\n', links({ base: '/' }));
  assert.doesNotMatch(out, /Title/);
  assert.match(out, /href="\/concepts\/modules\/"/);
  assert.match(out, /src="https:\/\/raw\.githubusercontent\.com\/babarot\/dotfiles\/main\/flake\.nix"/);
});

test('alerts makes a box of an alert, in the language of the page', () => {
  assert.match(html('> [!NOTE]\n> text', alerts()), /class="dot-alert dot-alert-note"[\s\S]*Note[\s\S]*text/);
  assert.match(html('> [!NOTE]\n> text', alerts(), 'docs/concepts/shell.ja.md'), /補足/);
  assert.match(html('> plain', alerts()), /<blockquote>/);
});

test('tables puts a table in a box', () => {
  assert.match(html('| a |\n|---|\n| b |\n', tables()), /<div class="dot-table">\s*<table>[\s\S]*<\/table>\s*<\/div>/);
});
