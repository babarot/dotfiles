import { defineCollection } from 'astro:content';
import { z } from 'astro/zod';
import { glob } from 'astro/loaders';
import { docsSchema } from '@astrojs/starlight/schema';
import { readFileSync } from 'node:fs';
import path from 'node:path';
import { entryId, pageOf, pageUrl, patterns, repoPath, repoRoot, sourceHash } from './lib/pages.mjs';

const files = glob({
  base: repoRoot,
  pattern: patterns,
  generateId: ({ entry }) => entryId(pageOf(entry)!),
});

// The repository's Markdown was not written for Starlight, so its
// frontmatter is filled in here rather than added to every file:
// - title: docs have no frontmatter and SKILL.md has `name`, so it is the
//   first H1, then the skill's name.
// - banner: a translation records the sha256 of its English source in
//   `source_sha256`; when the source has changed since, the page says so.
const loader = {
  name: 'repository-markdown',
  load: (ctx: any) =>
    files.load({
      ...ctx,
      parseData: (entry: any) => {
        const data = { ...entry.data };
        const rel = repoPath(entry.filePath);
        const page = pageOf(rel)!;
        if (!data.title) {
          const body = readFileSync(path.join(repoRoot, rel), 'utf8');
          data.title = body.match(/^# (.+)$/m)?.[1] ?? data.name ?? page.id.split('/').pop();
        }
        if (page.locale && data.source_sha256 !== sourceHash(page.source)) {
          const en = pageUrl(import.meta.env.BASE_URL, page.id);
          data.banner = {
            content: `この訳は、英語版が変わった後に更新されていません。<a href="${en}">英語版</a>と照らし合わせてください。`,
          };
        }
        return ctx.parseData({ ...entry, data });
      },
    }),
};

export const collections = {
  docs: defineCollection({
    loader,
    schema: docsSchema({
      extend: z.object({
        // SKILL.md
        name: z.string().optional(),
        // A translation: the sha256 of the English file it was made from
        source_sha256: z.string().optional(),
      }),
    }),
  }),
};
