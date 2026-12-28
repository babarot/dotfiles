// Fails the build when the sidebar's list of pages (src/lib/sidebar.mjs) and the
// docs do not match, or a skill has no section. The dev server only warns: it
// would otherwise stop while a page is being added, moved or renamed.
import { sidebarProblems } from '../lib/sidebar.mjs';

const hint = 'The list of pages is `groups` in docs/_site/src/lib/sidebar.mjs.';

/** @returns {import('astro').AstroIntegration} */
export default function sidebar() {
  return {
    name: 'dotfiles-sidebar',
    hooks: {
      'astro:config:setup': ({ command, logger }) => {
        const problems = sidebarProblems();
        if (problems.length === 0) return;
        const message = [...problems, hint].join('\n');
        if (command !== 'dev') throw new Error(message);
        logger.warn(message);
      },
    },
  };
}
