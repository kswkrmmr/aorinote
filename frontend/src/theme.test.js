import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import { describe, expect, it } from 'vitest'
import { contrastRatio } from '@/lib/contrast'

// Vitest は CSS を import すると中身を空にするので、ファイルを直接読む
const readCss = (name) => readFileSync(join(import.meta.dirname, name), 'utf8')
const indexCss = readCss('index.css')
const appCss = readCss('App.css')

// :root に書いた「--名前: 値;」を読み取る。:root が複数あるときは後に書いたものを優先する
function rootVariables(css) {
  const variables = {}
  for (const [, block] of css.matchAll(/:root\s*\{([^}]*)\}/g)) {
    for (const [, name, value] of block.matchAll(/(--[\w-]+)\s*:\s*([^;]+);/g)) {
      variables[name] = value.trim()
    }
  }
  return variables
}

const variables = rootVariables(indexCss)

// issue #16 で決めた色
const THEME = {
  '--background': '#100d16',
  '--card': '#1b1724',
  '--border': '#332d40',
  '--input': '#332d40',
  '--foreground': '#ece8f4',
  '--muted-foreground': '#a39db3',
  '--primary': '#8b3fe0',
  '--primary-foreground': '#ffffff',
  '--brand': '#c08cff',
  '--partner-bubble': '#272231',
  '--destructive': '#ff5c7a',
}

// 文字と、その文字を置く背景の組み合わせ
const READABLE_PAIRS = [
  ['--foreground', '--background'],
  ['--muted-foreground', '--background'],
  ['--muted-foreground', '--card'],
  ['--primary-foreground', '--primary'],
  ['--brand', '--background'],
  ['--destructive', '--background'],
  ['--destructive', '--card'],
  ['--foreground', '--partner-bubble'],
]

describe('ダークテーマの色', () => {
  it('常にダーク表示にする', () => {
    expect(indexCss).toMatch(/color-scheme:\s*dark/)
    expect(indexCss).not.toMatch(/color-scheme:\s*light/)
  })

  it.each(Object.entries(THEME))('%s は %s になっている', (name, value) => {
    expect(variables[name]?.toLowerCase()).toBe(value)
  })

  it.each(READABLE_PAIRS)('%s と %s のコントラスト比が 4.5 以上ある', (text, background) => {
    expect(contrastRatio(variables[text], variables[background])).toBeGreaterThanOrEqual(4.5)
  })

  it('白系の予備の色と、青緑の光り方が残っていない', () => {
    for (const css of [indexCss, appCss]) {
      expect(css).not.toMatch(/#e5e7eb/i)
      expect(css).not.toMatch(/45,\s*155,\s*150/)
    }
  })
})
