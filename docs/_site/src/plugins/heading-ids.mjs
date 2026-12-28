// A Sätteri hast plugin that gives the headings of a translation the IDs of
// the English headings they translate. Links are written against the English
// files (./x.md#some-heading), so with IDs made from the Japanese text every
// one of them would miss its section on the Japanese pages.
//
// Headings are matched by position. A translation whose headings are not the
// English ones, level by level, is behind its source: it keeps the IDs Astro
// makes from its own text, and the page already says it is out of date.
import { satteriHeadingIdsPlugin } from '@astrojs/markdown-satteri';
import { readFileSync } from 'node:fs';
import path from 'node:path';
import { markdownToHtml } from 'satteri';
import { pageOf, repoPath, repoRoot } from '../lib/pages.mjs';

const tags = ['h1', 'h2', 'h3', 'h4', 'h5', 'h6'];
const levels = (/** @type {{ depth: number }[]} */ headings) => headings.map((h) => h.depth).join();

/** The headings of a Markdown file below its title, as Astro would list them. */
function headingsOf(file) {
  const source = readFileSync(path.join(repoRoot, file), 'utf8').replace(/^---\n[\s\S]*?\n---\n/, '');
  const { data } = markdownToHtml(source, {
    hastPlugins: [satteriHeadingIdsPlugin()],
    data: { astro: { frontmatter: {}, headings: [] } },
  });
  // The first H1 is the page's title, which links.mjs drops from the body.
  const title = data.astro.headings.findIndex((h) => h.depth === 1);
  return data.astro.headings.filter((_, i) => i !== title);
}

export default function headingIds() {
  return ({ fileURL }) => {
    if (!fileURL) return null;
    const file = repoPath(fileURL);
    const page = pageOf(file);
    if (!page?.locale) return null;
    const english = headingsOf(page.source);
    if (levels(english) !== levels(headingsOf(file))) return null;
    let i = 0;
    return {
      name: 'dotfiles-heading-ids',
      element: {
        filter: tags,
        visit(node, ctx) {
          const heading = english[i++];
          if (heading) ctx.setProperty(node, 'id', heading.slug);
        },
      },
    };
  };
}
