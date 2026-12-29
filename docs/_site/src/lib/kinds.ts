// The kind of page, which its directory says
const kinds: Record<string, { en: string; ja: string }> = {
  guides: { en: 'Guide', ja: 'ガイド' },
  concepts: { en: 'Concept', ja: '仕組み' },
  reference: { en: 'Reference', ja: 'リファレンス' },
  skills: { en: 'Skill', ja: 'Skill' },
  'repo-skills': { en: 'Skill', ja: 'Skill' },
};

/** The name of a page's kind, from the page's id with or without its locale. */
export const kindOf = (id: string, lang: 'en' | 'ja') => kinds[id.replace(/^ja\//, '').split('/')[0]]?.[lang];
