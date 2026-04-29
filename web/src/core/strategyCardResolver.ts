import type { GeneratedEvent, StrategyCard, StateEffect } from '../types/game'

export interface CardResolveResult {
  effect: StateEffect
  synergyScore: number
  summary: string
}

const combineEffect = (a: StateEffect, b: StateEffect): StateEffect => ({
  treasury: (a.treasury ?? 0) + (b.treasury ?? 0),
  risk: (a.risk ?? 0) + (b.risk ?? 0),
  stability: (a.stability ?? 0) + (b.stability ?? 0),
  cognition: (a.cognition ?? 0) + (b.cognition ?? 0),
  inflation: (a.inflation ?? 0) + (b.inflation ?? 0),
  interestRate: (a.interestRate ?? 0) + (b.interestRate ?? 0),
  creditSpread: (a.creditSpread ?? 0) + (b.creditSpread ?? 0),
  unemployment: (a.unemployment ?? 0) + (b.unemployment ?? 0),
  marketMood: (a.marketMood ?? 0) + (b.marketMood ?? 0),
})

export const resolveCardVsEvent = (
  card: StrategyCard,
  event: GeneratedEvent,
): CardResolveResult => {
  const cardTagSet = new Set(card.tags)
  const counterHits = event.counterTags.filter((tag) => cardTagSet.has(tag)).length
  const wrongWayHits = event.triggerTags.filter((tag) => cardTagSet.has(tag)).length
  const synergyScore = counterHits * 2 - wrongWayHits

  const synergyEffect: StateEffect = {
    treasury: synergyScore * 8,
    risk: synergyScore >= 0 ? -Math.abs(synergyScore * 2) : Math.abs(synergyScore * 2),
    stability: synergyScore * 2,
    cognition: synergyScore > 0 ? 2 : 0,
  }

  const finalEffect = combineEffect(card.effect, synergyEffect)
  const summary =
    synergyScore >= 2
      ? '策略与事件高度匹配，形成了跨回合优势。'
      : synergyScore >= 0
        ? '策略基本匹配，风险可控但收益一般。'
        : '策略方向与事件冲突，收益被明显侵蚀。'

  return { effect: finalEffect, synergyScore, summary }
}
