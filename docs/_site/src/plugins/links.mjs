// A Sätteri mdast plugin (Astro's Markdown processor) that fits a
// repository Markdown file to the site without changing the file:
// - Relative links are written for GitHub. A link to another page becomes
//   that page's URL; a link to any other file goes to the file on GitHub.
// - The page title is the first H1 (src/content.config.ts), which Starlight
//   prints above the body, so that H1 is dropped from the body.
import { existsSync, statSync } from 'node:fs';
import path from 'node:path';
import { pageOf, pageUrl, repoPath, repoRoot, repoUrl } from '../lib/pages.mjs';

const raw = `${repoUrl.replace('github.com', 'raw.githubusercontent.com')}/main/`;

/**
 * Where a relative link in a page should go: the site's page when the target
 * is a page, else the file on GitHub. Absolute URLs and anchors are kept.
 * @param {string} url the link as written
 * @param {string} fromDir the directory of the English source, which the
 *   links of a translation are written against too
 * @param {string} locale the locale of the page holding the link
 * @param {string} base the site's base path
 */
export function rewriteLink(url, fromDir, locale, base) {
  if (!url || /^[a-z][a-z0-9+.-]*:/i.test(url) || url.startsWith('#') || url.startsWith('/')) return url;
  const [rel, hash = ''] = url.split(/(?=#)/);
  const target = path.posix.normalize(path.posix.join(fromDir, decodeURI(rel))).replace(/\/$/, '');
  if (target.startsWith('..')) return url;
  const abs = path.join(repoRoot, target);
  if (!existsSync(abs)) return url;
  const page = pageOf(target);
  if (page && !page.locale) return pageUrl(base, page.id, locale) + hash;
  const kind = statSync(abs).isDirectory() ? 'tree' : 'blob';
  return `${repoUrl}/${kind}/main/${target}${hash}`;
}

/** @param {{ base: string }} options */
export default function links({ base }) {
  return ({ fileURL }) => {
    if (!fileURL) return null;
    const page = pageOf(repoPath(fileURL));
    if (!page) return null;
    const fromDir = path.posix.dirname(page.source);
    let titleDropped = false;
    const fix = (node, ctx) => {
      const url = rewriteLink(node.url, fromDir, page.locale, base);
      if (url !== node.url) ctx.setProperty(node, 'url', url);
    };
    return {
      name: 'dotfiles-links',
      heading(node, ctx) {
        if (titleDropped || node.depth !== 1) return;
        titleDropped = true;
        ctx.removeNode(node);
      },
      link: fix,
      definition: fix,
      image(node, ctx) {
        // An image has to come as bytes, not as GitHub's page for the file.
        const url = rewriteLink(node.url, fromDir, page.locale, base).replace(`${repoUrl}/blob/main/`, raw);
        if (url !== node.url) ctx.setProperty(node, 'url', url);
      },
    };
  };
}
