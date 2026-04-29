interface MetaProgression {
  bestScoreByChapter: Record<string, number>
  unlockedChapters: string[]
  unlockedKnowledge: string[]
}

const KEY = 'finance_fun_meta_v2'

const fallback: MetaProgression = {
  bestScoreByChapter: {},
  unlockedChapters: ['era_1929'],
  unlockedKnowledge: [],
}

export const loadMeta = (): MetaProgression => {
  const raw = localStorage.getItem(KEY)
  if (!raw) return fallback
  try {
    const parsed = JSON.parse(raw) as Partial<MetaProgression>
    return {
      bestScoreByChapter: parsed.bestScoreByChapter ?? {},
      unlockedChapters: parsed.unlockedChapters ?? ['era_1929'],
      unlockedKnowledge: parsed.unlockedKnowledge ?? [],
    }
  } catch {
    return fallback
  }
}

export const saveMeta = (meta: MetaProgression): void => {
  localStorage.setItem(KEY, JSON.stringify(meta))
}

export const computeScore = (treasury: number, risk: number, stability: number, cognition: number): number =>
  Math.round(treasury + stability * 9 + cognition * 6 - risk * 8)

export const updateBestScore = (
  chapterId: string,
  score: number,
  meta: MetaProgression,
): { meta: MetaProgression; isNewRecord: boolean } => {
  const prev = meta.bestScoreByChapter[chapterId] ?? -Infinity
  const isNewRecord = score > prev
  if (!isNewRecord) return { meta, isNewRecord: false }
  return {
    isNewRecord: true,
    meta: {
      ...meta,
      bestScoreByChapter: { ...meta.bestScoreByChapter, [chapterId]: score },
    },
  }
}

export type { MetaProgression }
