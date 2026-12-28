// Which Markdown files in the repository become pages, and the page each
// one becomes. The files stay where they are (docs/, the skills); the site
// reads them in place, so nothing here is copied.
//
// Shared by the content loader (src/content.config.ts), the Markdown plugins
// and the sidebar (sidebar.mjs), so a link and the page it points to always
// agree on the URL.
import { createHash } from 'node:crypto';
import { existsSync, readFileSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

// pnpm runs every script from docs/_site, two levels below the root. Not from
// import.meta.url: the build bundles this file into another directory.
export const repoRoot = path.resolve(process.cwd(), '../..');
if (!existsSync(path.join(repoRoot, 'flake.nix'))) throw new Error('Run this from docs/_site');

export const repoUrl = 'https://github.com/babarot/dotfiles';

// Globs relative to the repository root. A translation sits beside what it
// translates: docs/x.ja.md for docs/x.md, and <skill>/i18n/ja.md for a
// skill's SKILL.md. The skill's is never named SKILL.md, so agents that
// look for skills by that name never load it.
export const patterns = [
  'docs/**/*.md',
  '!docs/_site/**',
  '!docs/tmp/**',
  'home/skills/*/SKILL.md',
  'home/skills/*/i18n/ja.md',
  'nix/home-manager/tools/*/*/SKILL.md',
  'nix/home-manager/tools/*/*/i18n/ja.md',
  '.claude/skills/*/SKILL.md',
  '.claude/skills/*/i18n/ja.md',
];

/** The path from the repository root of a file Astro names, by URL or by path. */
export const repoPath = (/** @type {string | URL} */ file) =>
  path.relative(repoRoot, file instanceof URL || file.startsWith('file:') ? fileURLToPath(file) : path.resolve(file));

/**
 * The page a repository file becomes, or null if it is not one.
 * id: the page's path without the locale; locale: '' for English, 'ja' for
 * a translation; source: the English file the page is (or translates).
 * @param {string} file path relative to the repository root
 */
export function pageOf(file) {
  let m = file.match(/^docs\/(.+?)(\.ja)?\.md$/);
  if (m && !file.startsWith('docs/_site/') && !file.startsWith('docs/tmp/')) {
    const id = m[1] === 'README' ? 'index' : m[1].replace(/\/README$/, '');
    return { id: id.toLowerCase(), locale: m[2] ? 'ja' : '', source: `docs/${m[1]}.md` };
  }
  // home/skills are mine, linked into ~/.claude/skills and ~/.agents/skills,
  // and so are those beside the tool they are of no use without
  // (nix/home-manager/tools/<tool>/<skill>); installed they share one
  // directory, so their names do not collide. .claude/skills are this
  // repository's own. A skill whose text is in another repository, which Nix
  // fetches, is no page here.
  m = file.match(/^(home\/skills|nix\/home-manager\/tools\/[^/]+|\.claude\/skills)\/([^/]+)\/(SKILL\.md|i18n\/ja\.md)$/);
  if (m) {
    const id = `${m[1] === '.claude/skills' ? 'repo-skills' : 'skills'}/${m[2]}`;
    return { id: id.toLowerCase(), locale: m[3] === 'SKILL.md' ? '' : 'ja', source: `${m[1]}/${m[2]}/SKILL.md` };
  }
  return null;
}

/**
 * The collection entry id: Starlight takes the first segment as the locale.
 * A locale's top page is the locale alone (`ja`), as Astro would name
 * ja/index.md; as `ja/index` Starlight does not see it as the translation of
 * the top page and builds a second page at the same URL.
 */
export const entryId = (/** @type {{id: string, locale: string}} */ p) =>
  p.locale && p.id === 'index' ? p.locale : (p.locale ? `${p.locale}/` : '') + p.id;

/** The URL of a page, under the site's base. */
export function pageUrl(base, id, locale = '') {
  const root = base.endsWith('/') ? base : `${base}/`;
  const prefix = locale ? `${locale}/` : '';
  return id === 'index' ? `${root}${prefix}` : `${root}${prefix}${id}/`;
}

/** sha256 of a repository file, as a translation records its source. */
export function sourceHash(file) {
  return createHash('sha256').update(readFileSync(path.join(repoRoot, file))).digest('hex');
}
