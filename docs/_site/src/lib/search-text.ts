// What the two searches say (Search.astro and MenuSearch.astro).
const ja = {
  label: '検索',
  placeholder: 'ドキュメントを検索',
  hint: 'ページの名前、見出し、本文の語で探せます',
  select: '選ぶ',
  open: '開く',
  close: '閉じる',
  clear: '入力を消す',
  loading: '索引を読み込んでいます',
  none: '「{q}」に当たるページはありません',
  failed: '検索できませんでした。もう一度入力してください',
  noindex: '検索の索引がありません。索引はビルドのときに作られるので、開発サーバーでは検索できません。docs/_site で:',
};

const en: typeof ja = {
  label: 'Search',
  placeholder: 'Search the docs',
  hint: 'Search by page title, heading or any word in the text',
  select: 'Select',
  open: 'Open',
  close: 'Close',
  clear: 'Clear',
  loading: 'Loading the index',
  none: 'No page matches “{q}”',
  failed: 'The search failed. Type again to retry',
  noindex: 'No search index. It is made when the site is built, so the dev server has none. In docs/_site run:',
};

export type SearchText = typeof ja;
export const searchText = (lang?: string): SearchText => (lang === 'ja' ? ja : en);

// Builds the index the dev server does not have.
export const indexCommand = 'pnpm build && pnpm preview';
