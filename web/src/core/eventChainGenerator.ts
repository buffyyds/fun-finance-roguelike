import { eventTemplates } from '../content/eventTemplates'
import { macroSignals } from '../content/macroSignals'
import type { EconomyState, EventTemplate, GeneratedEvent, MacroSignal } from '../types/game'

const inRange = (signal: MacroSignal, value: number): boolean => {
  if (signal.min !== undefined && value < signal.min) return false
  if (signal.max !== undefined && value > signal.max) return false
  return true
}

const pickWeighted = <T,>(
  items: T[],
  getWeight: (item: T) => number,
  seedNoise = 0,
): T => {
  const weighted = items.map((item) => ({ item, weight: Math.max(0.01, getWeight(item) + seedNoise) }))
  const total = weighted.reduce((sum, it) => sum + it.weight, 0)
  let roll = Math.random() * total
  for (const entry of weighted) {
    roll -= entry.weight
    if (roll <= 0) return entry.item
  }
  return weighted[weighted.length - 1].item
}

const scoreTemplate = (template: EventTemplate, tags: Set<string>): number => {
  let score = template.baseWeight
  const hitCount = template.triggerTags.filter((tag) => tags.has(tag)).length
  score += hitCount * 0.55
  return score
}

export const generateEventChain = (state: EconomyState): GeneratedEvent[] => {
  const activeSignals = macroSignals.filter((signal) =>
    inRange(signal, state[signal.metric] as number),
  )

  const activeTags = new Set<string>(state.momentumTags)
  for (const signal of activeSignals) {
    for (const tag of signal.tags) activeTags.add(tag)
  }

  const primary = pickWeighted(
    eventTemplates,
    (template) => scoreTemplate(template, activeTags),
    Math.random() * 0.2,
  )

  const secondaryCandidates = eventTemplates.filter((event) => event.id !== primary.id)
  const secondary = pickWeighted(
    secondaryCandidates,
    (template) => scoreTemplate(template, activeTags) * 0.8,
    Math.random() * 0.2,
  )

  return [primary, secondary].map((template, index) => ({
    id: `${template.id}_${state.round}_${index}`,
    title: template.title,
    summary: template.summary,
    whyItMatters: template.whyItMatters,
    historyRef: template.historyRef,
    chainDepth: index + 1,
    impact: template.impact,
    triggerTags: template.triggerTags,
    counterTags: template.counterTags,
  }))
}
