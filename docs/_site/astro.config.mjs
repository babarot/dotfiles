// @ts-check
import { defineConfig } from 'astro/config';
import starlight from '@astrojs/starlight';
import mermaid from 'astro-mermaid';
import { satteri } from '@astrojs/markdown-satteri';
import fonts from './src/integrations/fonts/index.mjs';
import sidebar from './src/integrations/sidebar.mjs';
import alerts from './src/plugins/alerts.mjs';
import headingIds from './src/plugins/heading-ids.mjs';
import links from './src/plugins/links.mjs';
import tables from './src/plugins/tables.mjs';
import { repoUrl } from './src/lib/pages.mjs';
import { sidebarItems } from './src/lib/sidebar.mjs';

// Served from / by default; a host that serves it under a path sets both.
const base = process.env.BASE_PATH || '/';
const site = process.env.SITE_URL || 'http://localhost:4321';

export default defineConfig({
  site,
  base,
  markdown: { processor: satteri({ mdastPlugins: [links({ base }), tables(), alerts()], hastPlugins: [headingIds()] }) },
  integrations: [
    sidebar(),
    fonts({ base }),
    mermaid({ mermaidConfig: { fontFamily: "'Geist Variable', 'Noto Sans JP Variable', sans-serif" } }),
    starlight({
      title: 'dotfiles',
      description: "babarot's macOS environment, declared in one Nix flake",
      // English is the source; Japanese pages are translations, and a page
      // without one shows the English with a notice.
      defaultLocale: 'root',
      locales: {
        root: { label: 'English', lang: 'en' },
        ja: { label: '日本語', lang: 'ja' },
      },
      // filePath is relative to docs/_site, like ../../docs/x.md
      editLink: { baseUrl: `${repoUrl}/edit/main/docs/_site/` },
      lastUpdated: false,
      pagination: false,
      components: {
        // The page header carries the edit link, so the footer's is dropped.
        EditLink: './src/components/Empty.astro',
        // Only the logo and the search; Starlight's switches are in Sidebar.astro.
        Header: './src/components/Header.astro',
        // Starlight draws a hero on its 404 page; no page here has one of its own.
        Hero: './src/components/NotFound.astro',
        // Narrow screens: no table of contents bar (as on minitube), and the
        // sidebar's own footer serves the menu too (Sidebar.astro).
        MobileTableOfContents: './src/components/Empty.astro',
        MobileMenuFooter: './src/components/Empty.astro',
        MobileMenuToggle: './src/components/MobileMenuToggle.astro',
        PageTitle: './src/components/PageTitle.astro',
        Search: './src/components/Search.astro',
        Sidebar: './src/components/Sidebar.astro',
        SiteTitle: './src/components/SiteTitle.astro',
        TableOfContents: './src/components/TableOfContents.astro',
        ThemeProvider: './src/components/ThemeProvider.astro',
        ThemeSelect: './src/components/ThemeSelect.astro',
      },
      customCss: [
        '@fontsource-variable/geist/index.css',
        '@fontsource-variable/noto-sans-jp/index.css',
        '@fontsource-variable/geist-mono/index.css',
        './src/styles/theme.css',
        './src/styles/starlight.css',
        './src/styles/markdown.css',
        './src/styles/search.css',
      ],
      // No entry for the top page: the logo leads there.
      sidebar: sidebarItems(),
    }),
  ],
});
