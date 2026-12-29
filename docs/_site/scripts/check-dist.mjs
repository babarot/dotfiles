// Checks the built site (dist/) and exits 1 on a link inside it that leads
// nowhere: a page or file that is not there, or a section its page does not
// have. Run it after `pnpm build`, as `pnpm check:dist`.
//
// A translation older than its English source is only a warning, so a fix to
// the English does not have to wait for one; the page itself says it is
// behind. Its sections may differ from the English until then, so a missing
// section on such a page is a warning too. A translation that is up to date has
// the sections and the outside links of its English.
//
// It also checks what an update of Starlight or Astro could take away without
// failing the build: the pages themselves, the markup starlight.css and the
// components count on, and the font preloads.
import { existsSync, globSync, readFileSync } from 'node:fs';
import path from 'node:path';
import { pageOf, pageUrl, patterns, repoRoot, sourceHash } from '../src/lib/pages.mjs';

const dist = path.resolve('dist');
// The path the site is served under, as in astro.config.mjs
const base = `/${process.env.BASE_PATH || ''}/`.replace(/\/+/g, '/');
const ci = Boolean(process.env.GITHUB_ACTIONS);
let failed = false;

/** @param {'error' | 'warning'} level @param {string} message */
function report(level, message) {
  if (level === 'error') failed = true;
  console.log(ci ? `::${level}::${message}` : `${level}: ${message}`);
}

const unescape = (/** @type {string} */ s) =>
  s.replace(/&#(\d+);|&#x([0-9a-f]+);/gi, (_, d, x) => String.fromCodePoint(d ? Number(d) : parseInt(x, 16)))
    .replace(/&quot;/g, '"').replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&amp;/g, '&');

/** The values of an attribute in a page. */
const values = (/** @type {string} */ html, /** @type {RegExp} */ re) =>
  Array.from(html.matchAll(re), (m) => unescape(m[1]));

/** URLs of the translations that are behind their source. */
const stale = new Set();
/** Every page there should be, and the translations with the English they are of. */
const expected = new Set([pageUrl(base, 'index'), pageUrl(base, 'index', 'ja')]);
const translations = [];
for (const file of globSync(patterns.filter((p) => !p.startsWith('!')), { cwd: repoRoot })) {
  const page = pageOf(file);
  if (!page) continue;
  if (!page.locale) {
    // Japanese pages are there without a translation too, in English
    for (const locale of ['', 'ja']) expected.add(pageUrl(base, page.id, locale));
    continue;
  }
  if (!existsSync(path.join(repoRoot, page.source))) {
    report('error', `${file} translates ${page.source}, which does not exist`);
    continue;
  }
  translations.push({ file, from: pageUrl(base, page.id), to: pageUrl(base, page.id, page.locale) });
  const recorded = readFileSync(path.join(repoRoot, file), 'utf8').match(/^source_sha256: *(\S+)/m)?.[1];
  if (recorded !== sourceHash(page.source)) {
    stale.add(pageUrl(base, page.id, page.locale));
    report('warning', `${file} is behind ${page.source}`);
  }
}

/** Every page by URL: the IDs it has and the links it holds. */
const pages = new Map();
for (const file of globSync('**/*.html', { cwd: dist })) {
  // Scripts hold HTML templates, whose links are not links yet
  const html = readFileSync(path.join(dist, file), 'utf8').replace(/<script\b[\s\S]*?<\/script>/g, '');
  const text = html.match(/<div[^>]*sl-markdown-content[\s\S]*?<\/main>/)?.[0] ?? '';
  pages.set(base + file.replace(/(^|\/)index\.html$/, '$1'), {
    ids: new Set(values(html, /\sid="([^"]*)"/g)),
    links: new Set(values(html, /<a\b[^>]*?\shref="([^"]*)"/g)),
    sections: values(text, /<h[1-6]\b[^>]*?\sid="([^"]*)"/g),
    outside: values(text, /<a\b[^>]*?\shref="(https?:[^"]*)"/g).sort(),
    html,
  });
}
if (pages.size === 0) report('error', 'dist/ has no pages; run `pnpm build` first');

for (const url of expected) if (!pages.has(url)) report('error', `${url} was not built`);

for (const { file, from, to } of translations) {
  const [en, ja] = [pages.get(from), pages.get(to)];
  if (!en || !ja || stale.has(to)) continue;
  if (en.sections.join() !== ja.sections.join()) report('error', `${file} does not have the headings of its English`);
  const differ = en.outside.filter((l) => !ja.outside.includes(l)).concat(ja.outside.filter((l) => !en.outside.includes(l)));
  if (differ.length > 0) report('error', `${file} does not have the links of its English: ${differ.join(', ')}`);
}

// One page with everything on it: folded sections, a table of contents, code.
const sample = pages.get(pageUrl(base, 'guides/setup-mac'))?.html ?? '';
const markup = [
  'class="header', 'id="starlight__sidebar"', 'popover', 'sidebar-pane',
  'sidebar-content', 'top-level', 'caret', 'main-frame', 'main-pane', 'content-panel', 'right-sidebar-container',
  'right-sidebar-panel', 'sl-container', 'sl-markdown-content', 'data-has-toc', 'starlight-lang-select', 'expressive-code',
  'class="dot-table"', 'class="dot-crumb"', 'data-fonts-pending', '<link rel="preload" as="font"',
];
for (const m of markup) if (!sample.includes(m)) report('error', `the setup guide has no ${m}, which the site's styles or scripts count on`);

if (!pages.get(`${base}404.html`)?.html.includes('dot-lost')) report('error', '404.html is not the one of components/NotFound.astro');

for (const locale of ['', 'ja']) {
  const url = pageUrl(base, 'index', locale);
  if (!pages.get(url)?.html.includes('dot-top')) report('error', `${url} is not the one of components/Top.astro`);
}

let count = 0;
for (const [from, { links }] of pages) {
  for (const link of links) {
    const url = new URL(link, `http://site.invalid${from}`);
    if (url.host !== 'site.invalid') continue;
    count++;
    const to = decodeURIComponent(url.pathname);
    const id = decodeURIComponent(url.hash.slice(1));
    const page = pages.get(to);
    if (!page) {
      const file = to.startsWith(base) && path.join(dist, to.slice(base.length));
      if (!file || !existsSync(file)) report('error', `${from} links to ${link}, which does not exist`);
    } else if (id && !page.ids.has(id)) {
      report(stale.has(to) ? 'warning' : 'error', `${from} links to ${link}, but the page has no such section`);
    }
  }
}
if (count === 0) report('error', 'no links were found in dist/');
console.log(`${pages.size} pages, ${count} internal links, ${stale.size} translations behind`);
process.exit(failed ? 1 : 0);
