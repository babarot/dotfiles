// Marks, in a table of contents, the section being read (aria-current="true").
//
// It is the last section whose heading has passed a line near the top of the
// window. The headings of short sections at the end never get up there, since
// the page stops scrolling first, so near the end the line comes down to meet
// them: each gets its turn, and the last one is marked at the bottom.

const LINE = 120;
/** The last section is marked this far before the very bottom. */
const END = 24;

export function markReading(links: HTMLAnchorElement[]) {
  const sections = links.flatMap((link) => {
    const heading = document.getElementById(decodeURIComponent(link.hash.slice(1)));
    return heading ? [{ link, heading }] : [];
  });
  const last = sections.at(-1);
  if (!last) return;

  // A section picked from the list stays marked until the reader scrolls on:
  // the page may not scroll far enough to bring its heading up to the line.
  let picked: HTMLAnchorElement | undefined;

  const mark = () => {
    const page = document.documentElement;
    const most = page.scrollHeight - page.clientHeight;
    const left = most - window.scrollY;
    const end = Math.min(END, most / 2);
    // How far below the line the last heading is still at the bottom of the page.
    const short = last.heading.getBoundingClientRect().top - left - LINE;
    let line = LINE;
    if (short > 0 && most > 0) {
      const range = Math.min(short, most - end);
      line += (short + 1) * Math.max(0, 1 - Math.max(0, left - end) / range);
    }
    const passed = sections.filter(({ heading }) => heading.getBoundingClientRect().top <= line);
    const current = picked ?? (passed.at(-1) ?? sections[0]).link;
    for (const { link } of sections) {
      if (link === current) link.setAttribute('aria-current', 'true');
      else link.removeAttribute('aria-current');
    }
  };

  for (const { link } of sections) {
    link.addEventListener('click', () => {
      picked = link;
      mark();
    });
  }
  const release = () => (picked = undefined);
  for (const type of ['wheel', 'touchmove', 'keydown', 'pointerdown']) {
    window.addEventListener(type, release, { passive: true });
  }
  window.addEventListener('scroll', mark, { passive: true });
  // The page's height changes with the window, and as fonts and images load.
  new ResizeObserver(mark).observe(document.body);
  mark();
}
