import { useEffect, useRef } from 'react'
import * as Phaser from 'phaser'

interface CardBattleArenaProps {
  risk: number
  stability: number
  round: number
}

export function CardBattleArena({ risk, stability, round }: CardBattleArenaProps) {
  const containerRef = useRef<HTMLDivElement | null>(null)
  const gameRef = useRef<Phaser.Game | null>(null)
  const barsRef = useRef<{ risk?: Phaser.GameObjects.Rectangle; stability?: Phaser.GameObjects.Rectangle }>({})

  useEffect(() => {
    if (!containerRef.current || gameRef.current) return

    class ArenaScene extends Phaser.Scene {
      create() {
        const width = 620
        this.add.rectangle(width / 2, 90, 600, 150, 0x0f1730, 0.9).setStrokeStyle(2, 0x314885)
        this.add.text(30, 26, '策略对抗演示', { fontSize: '18px', color: '#9fc4ff' })
        this.add.text(30, 56, '风险压力', { fontSize: '14px', color: '#ff8f8f' })
        this.add.text(30, 102, '组合韧性', { fontSize: '14px', color: '#8affc8' })
        barsRef.current.risk = this.add.rectangle(180, 64, 0, 16, 0xd75454).setOrigin(0, 0.5)
        barsRef.current.stability = this.add.rectangle(180, 110, 0, 16, 0x26b17a).setOrigin(0, 0.5)
      }
    }

    const game = new Phaser.Game({
      type: Phaser.CANVAS,
      width: 620,
      height: 180,
      parent: containerRef.current,
      backgroundColor: '#0a1022',
      scene: ArenaScene,
    })
    gameRef.current = game

    return () => {
      game.destroy(true)
      gameRef.current = null
      barsRef.current = {}
    }
  }, [])

  useEffect(() => {
    const riskBar = barsRef.current.risk
    const stabilityBar = barsRef.current.stability
    if (!riskBar || !stabilityBar) return
    const riskWidth = Math.max(8, Math.min(380, risk * 3.8))
    const stabilityWidth = Math.max(8, Math.min(380, stability * 3.8))
    riskBar.scene.tweens.add({ targets: riskBar, width: riskWidth, duration: 320, ease: 'Sine.easeOut' })
    stabilityBar.scene.tweens.add({
      targets: stabilityBar,
      width: stabilityWidth,
      duration: 320,
      ease: 'Sine.easeOut',
    })
  }, [risk, stability, round])

  return <div className="arena" ref={containerRef} />
}
