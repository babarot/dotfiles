// A Sätteri mdast plugin for GitHub's alerts: a blockquote whose first line
// is only [!NOTE], [!TIP], [!IMPORTANT], [!WARNING] or [!CAUTION]. It becomes
// a box with the kind as its title, drawn by markdown.css. As on GitHub, one
// inside a list or another quote stays a plain blockquote.
import { pageOf, repoPath } from '../lib/pages.mjs';

const titles = {
  note: { en: 'Note', ja: '補足' },
  tip: { en: 'Tip', ja: 'ヒント' },
  important: { en: 'Important', ja: '重要' },
  warning: { en: 'Warning', ja: '警告' },
  caution: { en: 'Caution', ja: '注意' },
};

export default function alerts() {
  return ({ fileURL }) => {
    const page = fileURL && pageOf(repoPath(fileURL));
    const lang = page?.locale === 'ja' ? 'ja' : 'en';
    return {
      name: 'dotfiles-alerts',
      blockquote(node, ctx) {
        if (ctx.parent(node)?.type !== 'root') return;
        const first = node.children[0];
        const text = first?.type === 'paragraph' ? first.children[0] : undefined;
        if (text?.type !== 'text') return;
        const m = text.value.match(/^\[!(note|tip|important|warning|caution)\][ \t]*(\n|$)/i);
        // Something else on the marker's line, such as a link or code
        if (!m || (!m[2] && first.children.length > 1)) return;
        const kind = m[1].toLowerCase();
        if (m[2]) ctx.setProperty(text, 'value', text.value.slice(m[0].length));
        else ctx.removeNode(first);
        ctx.prependChild(node, { type: 'html', value: `<p class="dot-alert-title">${titles[kind][lang]}</p>` });
        ctx.setProperty(node, 'data', {
          hName: 'div',
          hProperties: { className: ['dot-alert', `dot-alert-${kind}`], role: 'note' },
        });
      },
    };
  };
}
