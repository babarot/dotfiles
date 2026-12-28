// Finding the font files a page needs, for index.mjs (the built site) and
// dev.mjs (the dev server).

/** @typedef {{ family: string, url: string, ranges: number[][] }} Face */

/** @param {string} ranges the value of a unicode-range */
const parseRanges = (ranges) =>
  ranges.split(',').map((range) => {
    const [from, to = from] = range.trim().slice(2).split('-');
    return [parseInt(from.replaceAll('?', '0'), 16), parseInt(to.replaceAll('?', 'F'), 16)];
  });

/**
 * The font files of a stylesheet, with their family and characters.
 * @param {string} css
 * @returns {Face[]}
 */
export const facesOf = (css) =>
  [...css.matchAll(/@font-face\s*\{([^}]*)\}/g)].flatMap(([, face]) => {
    const family = face.match(/font-family:\s*["']?([^;"']+)/)?.[1];
    const url = face.match(/url\(["']?([^)"']+\.woff2)/)?.[1];
    const ranges = face.match(/unicode-range:\s*([^;}]+)/)?.[1];
    return family && url && ranges ? [{ family, url, ranges: parseRanges(ranges) }] : [];
  });

/** Text waits for its font instead of being drawn in another one first. */
export const waitForFont = (/** @type {string} */ css) =>
  css.replace(/font-display:\s*swap/g, 'font-display:block');

// The files of a page do not arrive at the same moment, so text would still
// appear in pieces and move. The page is shown once all it uses are there, or
// after a second without them; browsers keep the previous page on screen in
// the meantime. Opacity, not visibility: the sidebar sets its own visibility,
// and body keeps its background. Without JavaScript nothing is hidden.
const hide =
  '<style>html[data-fonts-pending] body>*{opacity:0!important}</style>' +
  "<script>document.documentElement.dataset.fontsPending='';" +
  "setTimeout(()=>delete document.documentElement.dataset.fontsPending,1000)</script>";
// At the end of body; reading offsetHeight lays the text out, which is what
// makes the browser start on the fonts it needs.
const show =
  '<script>document.body.offsetHeight;' +
  "Promise.allSettled([...document.fonts].filter((f)=>f.status==='loading').map((f)=>f.loaded))" +
  '.then(()=>delete document.documentElement.dataset.fontsPending)</script>';

/**
 * The page with a preload for each font file its own text needs, shown once
 * they are there.
 * @param {string} html
 * @param {Face[]} faces
 */
export function preload(html, faces) {
  // The text of a Japanese page is in Noto Sans JP (theme.css), and only its
  // diagrams are in Geist (astro.config.mjs). The code is in Geist Mono on
  // every page.
  const japanese = /<html[^>]*\slang="ja"/.test(html);
  const geist = !japanese || html.includes('class="mermaid"');
  const chars = [
    ...new Set(html.replace(/<(script|style)\b[\s\S]*?<\/\1>/g, '').replace(/<[^>]+>/g, '')),
  ].map((c) => /** @type {number} */ (c.codePointAt(0)));
  const urls = faces
    .filter((f) => japanese || !f.family.startsWith('Noto Sans JP'))
    .filter((f) => geist || f.family !== 'Geist Variable')
    .filter((f) => chars.some((c) => f.ranges.some(([from, to]) => c >= from && c <= to)))
    .map((f) => f.url);
  const links = [...new Set(urls)]
    .map((url) => `<link rel="preload" as="font" type="font/woff2" href="${url}" crossorigin>`)
    .join('');
  return html.replace(/<head[^>]*>/, (head) => head + links + hide).replace(/<\/body>/, () => `${show}</body>`);
}
