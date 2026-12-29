# docs/_site

The source of the docs site: an Astro + Starlight project, not built output. The underscore keeps it apart from the docs' own folders.

The top page is the only one written here ([src/components/Top.astro](./src/components/Top.astro), in both languages). The rest is the repository's Markdown, read where it lives:

| Pages | From |
|---|---|
| The docs by subject, and the list of them (`docs/README.md`) | `docs/**/*.md` |
| Skills | `home/skills/*/SKILL.md`, and a tool's own in `nix/home-manager/tools/<tool>/*/SKILL.md` |
| Repository skills | `.claude/skills/*/SKILL.md` |

Which file becomes which page is in [src/lib/pages.mjs](./src/lib/pages.mjs). The Markdown stays written for GitHub; [src/plugins/links.mjs](./src/plugins/links.mjs) turns its relative links into site URLs or GitHub URLs.

## Sidebar

`docs/` is split by kind of page (guides, concepts, reference); the sidebar is split by subject, so a concept and the reference on it sit together. Which page is where, and in what order, is the list `groups` in [src/lib/sidebar.mjs](./src/lib/sidebar.mjs). Moving a page in the sidebar changes neither its file nor its URL.

A new page in `docs/` has to be added there: the build fails on one that is not, and the dev server warns.

A skill is not listed there. It names its section in its own `SKILL.md`, so nothing here changes when it is added or deleted:

```yaml
metadata:
  category: agents
```

The categories are in `groups` too, and in [nix/skills-policy](../../nix/skills-policy/policy/category.rego), which stops a commit of a skill without a known one; add a new one to both. The build fails on a skill it cannot place; the dev server warns and shows it at the end of the skills. The skills in `.claude/skills` need none.

## Where things are

| Folder | What |
|---|---|
| [src/lib/](./src/lib) | which file is which page (`pages.mjs`), the sidebar (`sidebar.mjs`), and what several components share |
| [src/plugins/](./src/plugins) | what is done to the Markdown: links, alerts, tables, heading IDs |
| [src/integrations/](./src/integrations) | what hooks into Astro's build and dev server: the fonts, the check of the sidebar |
| [src/pages/](./src/pages) | the top page, English and Japanese |
| [src/components/](./src/components) | the parts that replace Starlight's and what the top page shows, each with its own styles |
| [src/styles/](./src/styles) | what belongs to no component: colors and variables (`theme.css`), Starlight's own markup (`starlight.css`), the text (`markdown.css`) |
| [test/](./test), [scripts/](./scripts) | tests of the code; checks of the built site |

## Translations

English is the source. A Japanese translation sits beside what it translates, and a page without one shows the English with a notice:

| English | Japanese |
|---|---|
| `docs/concepts/x.md` | `docs/concepts/x.ja.md` |
| `<skill>/SKILL.md` | `<skill>/i18n/ja.md` |

A skill's translation is never named `SKILL.md`, so agents that look for skills by that name do not load it. A translation records the sha256 of the English it was made from in `source_sha256`; when the English changes, its page says the translation is behind.

A translation keeps the headings of the English, in the same order and levels, and copies its link targets unchanged, `#anchor` included. [src/plugins/heading-ids.mjs](./src/plugins/heading-ids.mjs) gives each heading the ID of the English one, so the anchors work on both.

```sh
shasum -a 256 home/skills/land/SKILL.md
```

## Logo

`src/assets/logo.svg` is the logo everywhere: the sidebar, the page top on
narrow screens and the menu. It is inlined into the page, so the name draws in
the text color (`currentColor`) and the ghost in the `--logo-*` colors of
`src/styles/theme.css`, in both themes. The name is outlines of Playpen Sans
(OFL), so no font is loaded for it. `public/favicon.svg` is the same ghost with
bolder lines, its hands and ball closer in to leave it more room, and its colors
written in: it has no tile, so the white outline
shows it on a dark tab and the black line on a light one. `src/assets/logo-dark.svg` and
`logo-light.svg` are the logo with each theme's colors written in, for the
repository's README, where the page's colors are out of reach.
`src/assets/ghost.svg` is the ghost alone, for the top page. Change them all
together.

## Run

```sh
cd docs/_site
pnpm install
pnpm dev      # http://localhost:4321
pnpm build    # dist/
pnpm check       # types
pnpm test        # which file is which page, links, plugins, fonts
pnpm check:dist  # after a build: links, translations, the markup the styles count on
```

Astro keeps rendered pages between runs and looks only at a page's own file, so the dev server can show a translation as it was before its English changed. `pnpm dev --force` renders everything again; `pnpm build` always does.
