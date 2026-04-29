export type MetricKey =
  | 'treasury'
  | 'risk'
  | 'stability'
  | 'cognition'
  | 'inflation'
  | 'interestRate'
  | 'creditSpread'
  | 'unemployment'
  | 'marketMood'

export interface EconomyState {
  round: number
  targetRounds: number
  chapterId: string
  treasury: number
  risk: number
  stability: number
  cognition: number
  inflation: number
  interestRate: number
  creditSpread: number
  unemployment: number
  marketMood: number
  momentumTags: string[]
}

export interface StateEffect {
  treasury?: number
  risk?: number
  stability?: number
  cognition?: number
  inflation?: number
  interestRate?: number
  creditSpread?: number
  unemployment?: number
  marketMood?: number
}

export interface MacroSignal {
  id: string
  label: string
  description: string
  metric: MetricKey
  min?: number
  max?: number
  weight: number
  tags: string[]
}

export interface EventTemplate {
  id: string
  title: string
  summary: string
  whyItMatters: string
  historyRef: string
  triggerTags: string[]
  counterTags: string[]
  baseWeight: number
  impact: StateEffect
}

export interface GeneratedEvent {
  id: string
  title: string
  summary: string
  whyItMatters: string
  historyRef: string
  chainDepth: number
  impact: StateEffect
  triggerTags: string[]
  counterTags: string[]
}

export interface StrategyCard {
  id: string
  name: string
  description: string
  cost: number
  tags: string[]
  effect: StateEffect
}

export interface RoundOutcome {
  newState: EconomyState
  delta: StateEffect
  reasoning: string
  triggeredLearning: string
  historyAnchor: string
  isDefeat: boolean
  isVictory: boolean
}

export interface RunSnapshot {
  event: GeneratedEvent
  card: StrategyCard
  outcome: RoundOutcome
}
