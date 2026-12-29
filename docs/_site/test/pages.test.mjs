import assert from 'node:assert/strict';
import { globSync } from 'node:fs';
import { test } from 'node:test';
import { entryId, pageOf, pageUrl, patterns, repoRoot } from '../src/lib/pages.mjs';

test('pageOf names the page of a file', () => {
  const cases = {
    'docs/README.md': ['all-docs', ''],
    'docs/README.ja.md': ['all-docs', 'ja'],
    'docs/concepts/shell.md': ['concepts/shell', ''],
    'docs/concepts/shell.ja.md': ['concepts/shell', 'ja'],
    'docs/guides/README.md': ['guides', ''],
    'home/skills/land/SKILL.md': ['skills/land', ''],
    'home/skills/land/i18n/ja.md': ['skills/land', 'ja'],
    'nix/home-manager/tools/rex-workspaces/supervise/SKILL.md': ['skills/supervise', ''],
    '.claude/skills/x/SKILL.md': ['repo-skills/x', ''],
  };
  for (const [file, [id, locale]] of Object.entries(cases)) {
    const page = pageOf(file);
    assert.deepEqual([page?.id, page?.locale], [id, locale], file);
  }
  for (const file of ['README.md', 'docs/_site/README.md', 'docs/tmp/x.md', 'home/skills/land/notes.md']) {
    assert.equal(pageOf(file), null, file);
  }
});

test('every file of the patterns is a page of its own', () => {
  const exclude = patterns.filter((p) => p.startsWith('!')).map((p) => p.slice(1));
  const files = globSync(patterns.filter((p) => !p.startsWith('!')), { cwd: repoRoot, exclude });
  const ids = new Map();
  for (const file of files) {
    const page = pageOf(file);
    assert.ok(page, `${file} is no page`);
    const id = entryId(page);
    assert.equal(ids.get(id), undefined, `${file} and ${ids.get(id)} are the same page`);
    ids.set(id, file);
  }
});

test('pageUrl puts a page under the base, with or without its slash', () => {
  for (const base of ['/dotfiles', '/dotfiles/']) {
    assert.equal(pageUrl(base, 'index'), '/dotfiles/');
    assert.equal(pageUrl(base, 'index', 'ja'), '/dotfiles/ja/');
    assert.equal(pageUrl(base, 'concepts/shell', 'ja'), '/dotfiles/ja/concepts/shell/');
  }
});
