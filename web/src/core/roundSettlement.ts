import { applyStateEffect, nextRound } from './economyStateEngine'
import { resolveCardVsEvent } from './strategyCardResolver'
import { historyCases } from '../content/historyCases'
import type { EconomyState, GeneratedEvent, RoundOutcome, StateEffect, StrategyCard } from '../types/game'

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

export const settleRound = (
  state: EconomyState,
  eventChain: GeneratedEvent[],
  chosenCard: StrategyCard,
): RoundOutcome => {
  const primaryEvent = eventChain[0]
  const secondaryEvent = eventChain[1]
  const resolved = resolveCardVsEvent(chosenCard, primaryEvent)

  const chainPenalty: StateEffect = {
    treasury: Math.floor((secondaryEvent.impact.treasury ?? 0) * 0.6),
    risk: Math.floor((secondaryEvent.impact.risk ?? 0) * 0.6),
    stability: Math.floor((secondaryEvent.impact.stability ?? 0) * 0.6),
    marketMood: Math.floor((secondaryEvent.impact.marketMood ?? 0) * 0.5),
  }

  const mergedDelta = combineEffect(
    combineEffect(primaryEvent.impact, chainPenalty),
    resolved.effect,
  )

  const afterApplied = applyStateEffect(state, mergedDelta)
  const outcomeState = nextRound(afterApplied, [...chosenCard.tags, ...primaryEvent.triggerTags])

  const history = historyCases[primaryEvent.historyRef]
  const isDefeat = outcomeState.treasury <= 0 || outcomeState.risk >= 92 || outcomeState.stability <= 15
  const isVictory = outcomeState.round > state.targetRounds && !isDefeat

  return {
    newState: outcomeState,
    delta: mergedDelta,
    reasoning: `${resolved.summary} 次级冲击「${secondaryEvent.title}」在本回合造成连锁影响。`,
    triggeredLearning: history?.keyTakeaway ?? primaryEvent.whyItMatters,
    historyAnchor: history?.deepDive ?? primaryEvent.historyRef,
    isDefeat,
    isVictory,
  }
}
