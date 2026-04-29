import type { EconomyState, StateEffect } from '../types/game'

export const createInitialState = (): EconomyState => ({
  round: 1,
  targetRounds: 8,
  chapterId: 'era_1929',
  treasury: 1000,
  risk: 35,
  stability: 55,
  cognition: 0,
  inflation: 52,
  interestRate: 50,
  creditSpread: 48,
  unemployment: 44,
  marketMood: 50,
  momentumTags: [],
})

const clamp = (value: number, min: number, max: number): number =>
  Math.max(min, Math.min(max, value))

export const applyStateEffect = (
  state: EconomyState,
  effect: StateEffect,
): EconomyState => ({
  ...state,
  treasury: clamp(state.treasury + (effect.treasury ?? 0), 0, 99999),
  risk: clamp(state.risk + (effect.risk ?? 0), 0, 100),
  stability: clamp(state.stability + (effect.stability ?? 0), 0, 100),
  cognition: clamp(state.cognition + (effect.cognition ?? 0), 0, 100),
  inflation: clamp(state.inflation + (effect.inflation ?? 0), 0, 100),
  interestRate: clamp(state.interestRate + (effect.interestRate ?? 0), 0, 100),
  creditSpread: clamp(state.creditSpread + (effect.creditSpread ?? 0), 0, 100),
  unemployment: clamp(state.unemployment + (effect.unemployment ?? 0), 0, 100),
  marketMood: clamp(state.marketMood + (effect.marketMood ?? 0), 0, 100),
})

export const nextRound = (state: EconomyState, nextTags: string[]): EconomyState => ({
  ...state,
  round: state.round + 1,
  momentumTags: nextTags,
})
