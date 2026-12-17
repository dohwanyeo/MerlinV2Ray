import reportsRaw from "../../../data/research_reports.json";
import refsRaw from "../../../data/academic_references.json";

export interface DefinedTermEntry {
  termCode: string;
  nameEn: string;
  nameZh: string;
  descriptionEn: string;
  descriptionZh: string;
  alternateName: string[];
  wikidataQid: string;
}

export interface ReportSection {
  headingEn: string;
  headingZh: string;
  bodyEn: string[];
  bodyZh: string[];
}

export interface ResearchReport {
  reportNumber: string;
  slug: string;
  datePublished: string;
  version: string;
  titleEn: string;
  titleZh: string;
  subtitleEn: string;
  subtitleZh: string;
  abstractEn: string;
  abstractZh: string;
  keywords: string[];
  definedTerms: DefinedTermEntry[];
  citedIds: string[];
  tableCaptionEn: string;
  tableCaptionZh: string;
  tableHeadersEn: string[];
  tableHeadersZh: string[];
  tableRowsEn: string[][];
  tableRowsZh: string[][];
  sections: ReportSection[];
  doi: string;
  conceptDoi: string;
  zenodoRecordId: number;
  zenodoUrl: string;
  doiUrl: string;
  pdfMd5: string;
  pdfSha256: string;
  pdfBytes: number;
}

export interface AcademicReference {
  id: string;
  doi: string;
  url: string;
  title: string;
  authors: string[];
  year: number;
  venue: string;
  note: string;
}

export interface WikidataEntity {
  qid: string;
  sameAs: string;
  labelEn: string;
  labelZh: string;
  descEn: string;
}

export const RESEARCH_REPORTS: ResearchReport[] = reportsRaw.reports as ResearchReport[];
export const ACADEMIC_REFERENCES: AcademicReference[] = refsRaw.references as AcademicReference[];
export const WIKIDATA_ENTITIES: WikidataEntity[] = refsRaw.entities as WikidataEntity[];

const REF_MAP = new Map<string, AcademicReference>(ACADEMIC_REFERENCES.map((r) => [r.id, r]));
const ENT_MAP = new Map<string, WikidataEntity>(WIKIDATA_ENTITIES.map((e) => [e.qid, e]));

export function getCitedReferences(report: ResearchReport): AcademicReference[] {
  return report.citedIds.map((id) => REF_MAP.get(id)).filter((x): x is AcademicReference => Boolean(x));
}

export function getWikidataEntity(qid: string): WikidataEntity | undefined {
  return ENT_MAP.get(qid);
}

export function formatApaCitation(report: ResearchReport): string {
  return `Yeo, D. (2026). ${report.titleEn} (Technical Report ${report.reportNumber}, Version ${report.version}). MerlinV2Ray Project. Zenodo. https://doi.org/${report.doi}`;
}

export function formatBibtexCitation(report: ResearchReport): string {
  const key = `yeo2026_${report.reportNumber.toLowerCase().replace(/[^a-z0-9]/g, "")}`;
  return [
    `@techreport{${key},`,
    `  author      = {Yeo, Dohwan},`,
    `  title       = {{${report.titleEn}}},`,
    `  institution = {MerlinV2Ray Project},`,
    `  number      = {${report.reportNumber}},`,
    `  version     = {${report.version}},`,
    `  year        = {2026},`,
    `  month       = dec,`,
    `  doi         = {${report.doi}},`,
    `  url         = {https://doi.org/${report.doi}}`,
    `}`,
  ].join("\n");
}
