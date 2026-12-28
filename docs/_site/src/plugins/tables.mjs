// A Sätteri mdast plugin that puts each Markdown table in
// <div class="dot-table">, so markdown.css can draw it as a rounded box at the
// width of the text and scroll only the box when the table is wider.
export default function tables() {
  return () => ({
    name: 'dotfiles-table-box',
    table(node, ctx) {
      ctx.insertBefore(node, { type: 'html', value: '<div class="dot-table">' });
      ctx.insertAfter(node, { type: 'html', value: '</div>' });
    },
  });
}
