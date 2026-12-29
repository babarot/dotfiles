// The search behind the panel (Search.astro) and the menu's field
// (MenuSearch.astro). It reads Pagefind's index through its API (pagefind.js)
// and draws the hits itself, in the site's look (styles/search.css).
import { indexCommand, searchText } from './search-text';

type Sub = { url: string; title: string; excerpt: string };
type Hit = Sub & { subs: Sub[] };

let pagefind: any = null;
let loading: Promise<boolean> | null = null;

// Load the index once, for both searches; false when there is none. Called
// before there is a query, so that the first one has less to wait for. On the
// dev server there is none, and asking for a missing file can still answer
// 200 with a page, so the type is checked before the import. A miss is not
// remembered: once an index is built, the next search finds it without a
// reload.
export function load(): Promise<boolean> {
  if (pagefind) return Promise.resolve(true);
  loading ??= (async () => {
    const url = `${import.meta.env.BASE_URL.replace(/\/?$/, '/')}pagefind/pagefind.js`;
    try {
      const res = await fetch(url, { method: 'HEAD' });
      if (!res.ok || !(res.headers.get('content-type') ?? '').includes('javascript')) return false;
      const api = await import(/* @vite-ignore */ url);
      await api.options?.({ excerptLength: 24 });
      pagefind = api;
      // The import alone fetches no index. Not waited for: a search waits for it
      // itself, and a failure is then the search's.
      Promise.resolve(api.init?.()).catch(() => {});
      return true;
    } catch {
      return false;
    } finally {
      loading = null;
    }
  })();
  return loading;
}

async function find(q: string): Promise<Hit[]> {
  const res = await pagefind.search(q);
  const top: any[] = await Promise.all(res.results.slice(0, 8).map((r: any) => r.data()));
  return top.map((d) => ({
    url: d.url,
    title: d.meta?.title ?? d.url,
    excerpt: d.excerpt,
    subs: (d.sub_results ?? [])
      .filter((s: any) => s.url !== d.url && s.title !== d.meta?.title)
      .slice(0, 3)
      .map((s: any) => ({ url: s.url, title: s.title, excerpt: s.excerpt })),
  }));
}

const escape = (s: string) => s.replace(/[&<>"]/g, (c) => `&#${c.charCodeAt(0)};`);

const note = (text: string, command?: string) =>
  `<div class="note" role="status"><p>${escape(text)}</p>${command ? `<code>${escape(command)}</code>` : ''}</div>`;

// Pagefind's excerpts are HTML with <mark> around the matches; titles are text.
const row = (h: Sub, sub = false) =>
  `<a class="hit${sub ? ' sub' : ''}" href="${escape(h.url)}"><span class="title">${escape(h.title)}</span><span class="excerpt">${h.excerpt}</span></a>`;

const rows = (hits: Hit[]) =>
  hits.map((h) => `<section>${row(h)}${h.subs.map((s) => row(s, true)).join('')}</section>`).join('');

// A search that draws into one element. Returns what to call with each query.
// `drawn` runs after every change of the element. The text follows the page's
// language as it is now: the 404 page sets it after it has loaded.
export function searchInto(results: HTMLElement, { hint = false, drawn = () => {} } = {}) {
  let last = 0;
  return async (q: string) => {
    const my = ++last;
    let waiting = 0;
    const t = searchText(document.documentElement.lang);
    const draw = (html: string) => {
      clearTimeout(waiting);
      results.innerHTML = html;
      drawn();
    };

    const empty = q.trim() === '';
    if (empty) draw(hint ? note(t.hint) : '');
    if (empty && !hint) return;

    // Only when it takes a while, and not in place of the hits already there.
    if (!empty) {
      waiting = window.setTimeout(() => {
        if (my === last && !results.querySelector('.hit')) draw(note(t.searching));
      }, 150);
    }
    const ready = await load();
    if (my !== last) return;
    if (!ready) return draw(note(t.noindex, indexCommand));
    if (empty) return;

    try {
      const hits = await find(q);
      if (my === last) draw(hits.length > 0 ? rows(hits) : note(t.none.replace('{q}', () => q)));
    } catch {
      if (my === last) draw(note(t.failed));
    }
  };
}
