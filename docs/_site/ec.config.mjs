// Code blocks (Expressive Code). The syntax colors are greys on purpose:
// keys and punctuation muted, values bright, and only diff lines carry a
// hue, so a block does not outshout the text. Frames take the --dot-*
// tokens from src/styles/theme.css.
//
// Astro keeps the rendered pages between runs and does not notice a change
// here. After one, stop the dev server, delete .astro/data-store.json and
// start it again (without that the blocks lose their styles), and build with
// `pnpm build --force`.
import { defineEcConfig, ExpressiveCodeTheme } from '@astrojs/starlight/expressive-code';

function greys({ name, type, bg, fg, key, muted, comment, add, del }) {
  return new ExpressiveCodeTheme({
    name,
    type,
    colors: { 'editor.background': bg, 'editor.foreground': fg },
    tokenColors: [
      { settings: { foreground: fg } },
      { scope: ['comment', 'punctuation.definition.comment'], settings: { foreground: comment } },
      {
        scope: ['entity.name.tag', 'support.type.property-name', 'meta.object-literal.key', 'variable', 'constant.other.option', 'keyword', 'storage'],
        settings: { foreground: key },
      },
      { scope: ['punctuation', 'keyword.operator', 'meta.brace'], settings: { foreground: muted } },
      { scope: ['string', 'constant', 'entity.name.function', 'support.function'], settings: { foreground: fg } },
      { scope: ['markup.inserted'], settings: { foreground: add } },
      { scope: ['markup.deleted'], settings: { foreground: del } },
    ],
  });
}

export default defineEcConfig({
  themes: [
    greys({ name: 'dotfiles-dark', type: 'dark', bg: '#181918', fg: '#e8e8e6', key: '#a3a39f', muted: '#8f8f8a', comment: '#6f6f6b', add: '#3fb950', del: '#f85149' }),
    greys({ name: 'dotfiles-light', type: 'light', bg: '#f3f3f1', fg: '#1d1d1b', key: '#5f5f5b', muted: '#7a7a76', comment: '#8f8f8a', add: '#1a7f37', del: '#cf222e' }),
  ],
  useStarlightUiThemeColors: false,
  // A shell block would get a terminal window's title bar, which is empty here.
  defaultProps: {
    overridesByLang: { 'ansi,bash,bat,batch,cmd,console,fish,nu,nushell,powershell,ps,ps1,sh,shell,shellscript,shellsession,zsh': { frame: 'none' } },
  },
  styleOverrides: {
    borderRadius: '10px',
    borderColor: 'var(--dot-line)',
    codeBackground: 'var(--dot-bg-soft)',
    codeFontFamily: 'var(--__sl-font-mono)',
    codeFontSize: '0.8125rem',
    codeLineHeight: '1.7',
    uiFontFamily: 'var(--__sl-font)',
    frames: {
      frameBoxShadowCssValue: 'none',
      editorTabBarBackground: 'var(--dot-bg-soft)',
      editorActiveTabBackground: 'var(--dot-bg-soft)',
      editorActiveTabForeground: 'var(--dot-ink-3)',
      editorActiveTabIndicatorTopColor: 'transparent',
      editorTabBarBorderBottomColor: 'var(--dot-line)',
    },
  },
});
