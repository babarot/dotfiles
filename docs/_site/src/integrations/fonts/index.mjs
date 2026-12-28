// An Astro integration that keeps the text from changing shape after a page
// is shown. The fonts come in many small files, each for a range of
// characters (Noto Sans JP alone has over a hundred), and a browser asks for
// them only once it lays out the text. It would draw every page in a system
// font first and redraw it when they arrive, even from its cache. So:
// - Each page preloads the files its own text needs, which are then there
//   at the first paint or right after it.
// - font-display is `block`, not fontsource's `swap`: text that is still
//   waiting for its file is left blank, not drawn in a system font first.
//   Not `optional` either: each file is late or not on its own, so the font
//   would differ from one load to the next, and within a paragraph.
// - The page is shown once those files are there (preload.mjs).
import { globSync, readFileSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { facesOf, preload, waitForFont } from './preload.mjs';

/** @param {{ base: string }} options */
export default function fonts({ base }) {
  return {
    name: 'dotfiles-fonts',
    hooks: {
      'astro:config:setup': ({ command, addMiddleware }) => {
        if (command === 'dev') addMiddleware({ entrypoint: new URL('./dev.mjs', import.meta.url), order: 'pre' });
      },
      'astro:build:done': ({ dir, logger }) => {
        const dist = fileURLToPath(dir);
        const faces = [];
        for (const file of globSync('_astro/*.css', { cwd: dist })) {
          const css = readFileSync(path.join(dist, file), 'utf8');
          const found = facesOf(css);
          if (found.length === 0) continue;
          const cssUrl = new URL(`${base.replace(/\/$/, '')}/${file}`, 'http://site.invalid');
          faces.push(...found.map((f) => ({ ...f, url: new URL(f.url, cssUrl).pathname })));
          writeFileSync(path.join(dist, file), waitForFont(css));
        }
        // Without this, a change in how the CSS is written would quietly
        // bring the redraw back
        if (faces.length === 0) throw new Error('no @font-face with a unicode-range in the built CSS');

        for (const file of globSync('**/*.html', { cwd: dist })) {
          const page = path.join(dist, file);
          writeFileSync(page, preload(readFileSync(page, 'utf8'), faces));
        }
        logger.info(`${faces.length} font files, preloaded where a page needs them`);
      },
    },
  };
}
