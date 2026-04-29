import { useMemo, useState } from 'react'
import { createInitialState } from './core/economyStateEngine'
import { generateEventChain } from './core/eventChainGenerator'
import { settleRound } from './core/roundSettlement'
import { strategyCards } from './content/strategyCards'
import { computeScore, loadMeta, saveMeta, updateBestScore } from './meta/progression'
import { CardBattleArena } from './ui/CardBattleArena'
import type { GeneratedEvent, RunSnapshot, StrategyCard } from './types/game'
import './App.css'

function App() {
  const [state, setState] = useState(createInitialState)
  const [meta, setMeta] = useState(loadMeta)
  const [eventChain, setEventChain] = useState<GeneratedEvent[]>(() =>
    generateEventChain(createInitialState()),
  )
  const [cardChoices, setCardChoices] = useState<StrategyCard[]>(() =>
    [...strategyCards].sort(() => Math.random() - 0.5).slice(0, 4),
  )
  const [selectedCardId, setSelectedCardId] = useState<string>('')
  const [runLogs, setRunLogs] = useState<RunSnapshot[]>([])
  const [roundMessage, setRoundMessage] = useState('开局建议：先稳住风险，再追求收益。')
  const [gameStatus, setGameStatus] = useState<'running' | 'victory' | 'defeat'>('running')

  const currentScore = useMemo(
    () => computeScore(state.treasury, state.risk, state.stability, state.cognition),
    [state],
  )

  const bestScore = meta.bestScoreByChapter[state.chapterId] ?? null

  const rollNewCards = (): StrategyCard[] =>
    [...strategyCards].sort(() => Math.random() - 0.5).slice(0, 4)

  const resetRun = () => {
    const initial = createInitialState()
    setState(initial)
    setEventChain(generateEventChain(initial))
    setCardChoices(rollNewCards())
    setSelectedCardId('')
    setRunLogs([])
    setRoundMessage('新一局开始：注意观察事件链的连锁影响。')
    setGameStatus('running')
  }

  const executeRound = () => {
    if (!selectedCardId || gameStatus !== 'running') return
    const card = cardChoices.find((item) => item.id === selectedCardId)
    if (!card) return

    const outcome = settleRound(state, eventChain, card)
    const snapshot: RunSnapshot = { event: eventChain[0], card, outcome }
    setRunLogs((prev) => [snapshot, ...prev].slice(0, 12))

    const isVictoryByRound = outcome.newState.round > state.targetRounds && !outcome.isDefeat
    const nextStatus = outcome.isDefeat ? 'defeat' : isVictoryByRound ? 'victory' : 'running'
    setGameStatus(nextStatus)
    setRoundMessage(outcome.reasoning)

    if (nextStatus !== 'running') {
      const { meta: updatedMeta, isNewRecord } = updateBestScore(
        outcome.newState.chapterId,
        computeScore(
          outcome.newState.treasury,
          outcome.newState.risk,
          outcome.newState.stability,
          outcome.newState.cognition,
        ),
        meta,
      )
      if (isNewRecord) {
        setRoundMessage(`${outcome.reasoning} 你打破了章节最高分纪录。`)
      }
      setMeta(updatedMeta)
      saveMeta(updatedMeta)
    }

    setState(outcome.newState)
    setSelectedCardId('')
    if (!outcome.isDefeat && !isVictoryByRound) {
      setEventChain(generateEventChain(outcome.newState))
      setCardChoices(rollNewCards())
    }
  }

  return (
    <div className="shell">
      <header className="topbar">
        <div>
          <h1>财经学院：危机穿越计划</h1>
          <p>经营主线 + 事件链 + 策略卡对抗 + 历史复盘</p>
        </div>
        <button className="ghost" onClick={resetRun} type="button">
          重开本局
        </button>
      </header>

      <section className="dashboard">
        <div className="metric">回合 {state.round - 1}/{state.targetRounds}</div>
        <div className="metric">资金 {state.treasury.toFixed(0)}</div>
        <div className="metric">风险 {state.risk}</div>
        <div className="metric">稳定 {state.stability}</div>
        <div className="metric">认知 {state.cognition}</div>
        <div className="metric">评分 {currentScore}</div>
      </section>

      <CardBattleArena risk={state.risk} stability={state.stability} round={state.round} />

      <section className="board">
        <div className="event-panel">
          <h2>本回合事件链</h2>
          {eventChain.map((event) => (
            <article className="event-card" key={event.id}>
              <div className="event-title">
                <span className="chain-tag">链{event.chainDepth}</span>
                <strong>{event.title}</strong>
              </div>
              <p>{event.summary}</p>
              <small>历史锚点：{event.historyRef}</small>
            </article>
          ))}
          <p className="message">{roundMessage}</p>
        </div>

        <div className="cards-panel">
          <h2>策略卡战斗</h2>
          <div className="card-grid">
            {cardChoices.map((card) => (
              <button
                type="button"
                key={card.id}
                className={selectedCardId === card.id ? 'card active' : 'card'}
                onClick={() => setSelectedCardId(card.id)}
                disabled={gameStatus !== 'running'}
              >
                <strong>{card.name}</strong>
                <p>{card.description}</p>
                <small>成本 {card.cost} | 标签 {card.tags.join(' / ')}</small>
              </button>
            ))}
          </div>
          <button className="primary" onClick={executeRound} disabled={!selectedCardId || gameStatus !== 'running'}>
            结算本回合
          </button>
          {gameStatus !== 'running' && (
            <div className="end-state">
              <h3>{gameStatus === 'victory' ? '通关成功' : '挑战失败'}</h3>
              <p>章节最高分：{bestScore ?? '暂无记录'}</p>
              <p>你可以复盘本局，再开一局尝试不同策略链。</p>
            </div>
          )}
        </div>
      </section>

      <section className="coach">
        <h2>复盘教练</h2>
        <p>不是“做对这题”，而是“理解在什么环境下这个策略才有效”。</p>
        <div className="coach-list">
          {runLogs.length === 0 && <p>先完成一个回合，复盘内容会自动出现。</p>}
          {runLogs.map((log, index) => (
            <article key={`${log.event.id}_${index}`}>
              <h3>{log.event.title} × {log.card.name}</h3>
              <p><strong>学到的关键点：</strong>{log.outcome.triggeredLearning}</p>
              <p><strong>历史映射：</strong>{log.outcome.historyAnchor}</p>
            </article>
          ))}
        </div>
      </section>
    </div>
  )
}

export default App
