import routerGuidesData from "../../../data/router_guides.json";

export interface RouterGuideSection {
  heading: string;
  paragraphs: string[];
  code?: string;
}

export interface RouterGuideFaq {
  q: string;
  a: string;
}

export interface RouterGuideEntry {
  slug: string;
  code: string;
  categoryZh: string;
  categoryEn: string;
  titleZh: string;
  titleEn: string;
  descZh: string;
  descEn: string;
  h1Zh: string;
  h1En: string;
  leadZh: string;
  leadEn: string;
  primaryPackages: string[];
  matchedModels: string[];
  specHeadersZh: string[];
  specHeadersEn: string[];
  specRowsZh: string[][];
  specRowsEn: string[][];
  sectionsZh: RouterGuideSection[];
  sectionsEn: RouterGuideSection[];
  faqsZh: RouterGuideFaq[];
  faqsEn: RouterGuideFaq[];
  relatedGuides: string[];
  relatedRunbook: string;
}

export const ROUTER_GUIDES_UPDATED_AT: string = routerGuidesData.updatedAt;
export const ROUTER_GUIDES_PORTAL = routerGuidesData.portal;
export const ROUTER_GUIDES: RouterGuideEntry[] = routerGuidesData.guides as RouterGuideEntry[];

export function getRouterGuideBySlug(slug: string): RouterGuideEntry | undefined {
  return ROUTER_GUIDES.find((g) => g.slug === slug);
}
