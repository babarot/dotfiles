import type { StarlightRouteData } from '@astrojs/starlight/route-data';

/** The page's sections (h2). Starlight's first entry, "Overview", is the page's top. */
export const sectionsOf = (toc: StarlightRouteData['toc']) =>
  (toc?.items ?? []).filter((i) => i.slug !== '_top' && i.depth === 2);
