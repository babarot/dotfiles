// The sidebar: which page is where, and in what order. Edit `groups` to add a
// page; the rest of the file turns it into what Starlight takes, and finds
// what does not match the pages there are.
import { globSync, readFileSync } from 'node:fs';
import path from 'node:path';
import { pageOf, patterns, repoRoot } from './pages.mjs';

// Groups, whose names always show, and in the larger ones
// sections that fold. The directories sort the docs by kind, for whoever
// writes them; the sidebar sorts them by subject, since a reader comes
// looking for one. A concept and the reference on the same subject sit
// together. Guides are not split by subject: they are opened to get something
// done, so they have a group of their own.
//
// The docs are listed by hand, in reading order. The list is here and not in
// their frontmatter, which GitHub would show as a table above the text. Put a
// page where its subject is, and make a section when none fits rather than
// one for the rest; a group of up to about five pages needs none. A doc
// missing from the list fails the build (src/integrations/sidebar.mjs).
//
// A skill says its section itself, as `category` under `metadata` in its
// SKILL.md (the key the Agent Skills spec leaves to one's own tools), so that
// a skill is added or deleted, with its tool or alone, without a change here.
// Sections with `category` take those skills by name; `dir` takes a whole
// directory. A skill in neither fails the build too; the dev server shows it at
// the end of the group with `rest`.
/** @typedef {{ en: string, ja: string }} Label */
/** @typedef {{ label: Label, pages?: string[], category?: string, dir?: string }} Section */
/** @type {{ label: Label, pages?: string[], sections?: Section[], rest?: string }[]} */
export const groups = [
  {
    label: { en: 'Design', ja: '設計' },
    pages: ['concepts/dependencies', 'concepts/modules', 'reference/where-things-go', 'reference/dropped'],
  },
  {
    label: { en: 'Environment', ja: '環境' },
    pages: ['concepts/shell', 'concepts/ai-agents', 'concepts/github-keys'],
  },
  {
    // Rex is where the work is done; Herdr is only kept, so it comes last.
    label: { en: 'Daily work', ja: '日々の作業' },
    pages: ['concepts/workflow', 'reference/rex', 'concepts/herdr-and-rex', 'reference/herdr'],
  },
  {
    label: { en: 'Guides', ja: '手順' },
    sections: [
      {
        label: { en: 'Managing a Mac', ja: 'Mac の管理' },
        pages: ['guides/setup-mac', 'guides/migrate-mac', 'guides/maintenance', 'guides/patch-package'],
      },
      {
        label: { en: 'Adding tools', ja: 'ツールの追加' },
        pages: ['guides/install-from-git', 'guides/gist-cli', 'guides/rex-plugin'],
      },
    ],
  },
  {
    label: { en: 'Skills', ja: 'Skill' },
    sections: [
      { label: { en: 'Planning', ja: '計画' }, category: 'plan' },
      { label: { en: 'Research', ja: '調べもの' }, category: 'research' },
      { label: { en: 'Explaining', ja: '説明' }, category: 'explain' },
      { label: { en: 'Repository upkeep', ja: 'リポジトリ運用' }, category: 'repo' },
      { label: { en: 'Agents', ja: 'エージェント連携' }, category: 'agents' },
      { label: { en: 'Tracking', ja: '進捗と変化' }, category: 'track' },
      { label: { en: 'dotfiles only', ja: 'dotfiles 専用' }, dir: 'repo-skills' },
    ],
    rest: 'skills',
  },
];

const inDir = (/** @type {string} */ id, /** @type {string} */ dir) => id.startsWith(`${dir}/`);

/** `category` under `metadata` in a skill's frontmatter, if it has one. */
function categoryOf(/** @type {string} */ file) {
  const head = readFileSync(path.join(repoRoot, file), 'utf8').match(/^---\n([\s\S]*?)\n---\n/)?.[1] ?? '';
  return head.match(/^metadata:\n(?:[ \t]+.*\n)*?[ \t]+category:[ \t]*(\S+)/m)?.[1];
}

/** The English pages by id, without the list of them, which the top page links to. */
const englishPages = () =>
  patterns
    .filter((p) => !p.startsWith('!'))
    .flatMap((p) => globSync(p, { cwd: repoRoot }))
    .flatMap((file) => {
      const page = pageOf(file);
      if (!page || page.locale || page.id === 'all-docs') return [];
      return [{ id: page.id, category: inDir(page.id, 'skills') ? categoryOf(file) : undefined }];
    })
    .sort((a, b) => a.id.localeCompare(b.id));

/** The ids a section holds, of the pages there are. */
function idsIn(/** @type {Section} */ s, /** @type {ReturnType<typeof englishPages>} */ pages) {
  if (s.category) return pages.filter((p) => p.category === s.category).map((p) => p.id);
  if (s.dir) return pages.filter((p) => inDir(p.id, /** @type {string} */ (s.dir))).map((p) => p.id);
  return (s.pages ?? []).filter((id) => pages.some((p) => p.id === id));
}

/**
 * The groups with the pages in them: per group its own, its sections' and the
 * skills left over.
 */
function placed() {
  const pages = englishPages();
  return groups.map((g) => {
    const sections = (g.sections ?? []).map((s) => ({ label: s.label, ids: idsIn(s, pages) }));
    const taken = new Set(sections.flatMap((s) => s.ids));
    const rest = pages.filter((p) => g.rest && inDir(p.id, g.rest) && !taken.has(p.id)).map((p) => p.id);
    return { label: g.label, ids: idsIn({ label: g.label, pages: g.pages }, pages), sections, rest };
  });
}

/**
 * The sidebar for Starlight, which sees only src/content/docs by itself. A
 * slug item takes its label from the page's title, and on a Japanese page
 * from the translation's.
 */
export function sidebarItems() {
  const links = (/** @type {string[]} */ ids) => ids.map((slug) => ({ slug }));
  const named = (/** @type {Label} */ label) => ({ label: label.en, translations: { ja: label.ja } });
  return placed().map((g) => ({
    ...named(g.label),
    items: [
      ...links(g.ids),
      ...g.sections
        .filter((s) => s.ids.length > 0)
        // Folded, but for the section of the current page, which Starlight opens
        .map((s) => ({ ...named(s.label), collapsed: true, items: links(s.ids) })),
      ...links(g.rest),
    ],
  }));
}

/** What is wrong with the sidebar, one line each. */
export function sidebarProblems() {
  const docs = englishPages().map((p) => p.id).filter((id) => !inDir(id, 'skills') && !inDir(id, 'repo-skills'));
  const listed = groups.flatMap((g) => [...(g.pages ?? []), ...(g.sections ?? []).flatMap((s) => s.pages ?? [])]);
  const categories = groups.flatMap((g) => g.sections ?? []).flatMap((s) => s.category ?? []);
  return [
    ...docs.filter((id) => !listed.includes(id)).map((id) => `${id} is not in the sidebar`),
    ...listed.filter((id) => !docs.includes(id)).map((id) => `${id} is in the sidebar but is not a page`),
    ...listed.filter((id, i) => listed.indexOf(id) !== i).map((id) => `${id} is in the sidebar twice`),
    ...placed()
      .flatMap((g) => g.rest)
      .map((id) => `${id} is in no section: set metadata.category in its SKILL.md to one of ${categories.join(', ')}`),
  ];
}
