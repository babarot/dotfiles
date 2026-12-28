// The dev server's half of index.mjs, as an Astro middleware. There the font
// CSS is inline in each page, and Vite's client writes it again when its
// scripts run, which drops the loaded fonts and redraws the text. So the
// fonts' styles are made plain ones, without the scripts that rewrite them.
import { defineMiddleware } from 'astro:middleware';
import { facesOf, preload, waitForFont } from './preload.mjs';

export const onRequest = defineMiddleware(async (_, next) => {
  const response = await next();
  if (!response.headers.get('content-type')?.startsWith('text/html')) return response;
  /** @type {string[]} */
  const css = [];
  const html = (await response.text())
    .replace(/<style\b[^>]*data-vite-dev-id="[^"]*\/@fontsource[^"]*"[^>]*>([\s\S]*?)<\/style>/g, (_, style) => {
      css.push(style);
      return '';
    })
    .replace(/<script\b[^>]*src="[^"]*\/@fontsource[^"]*\.css"[^>]*><\/script>/g, '');
  const fonts = waitForFont(css.join('\n'));
  const headers = new Headers(response.headers);
  headers.delete('content-length');
  return new Response(
    preload(html, facesOf(fonts)).replace('</head>', () => `<style>${fonts}</style></head>`),
    { status: response.status, statusText: response.statusText, headers },
  );
});
