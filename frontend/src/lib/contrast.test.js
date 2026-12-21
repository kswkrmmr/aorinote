import { describe, expect, it } from 'vitest'
import { contrastRatio } from './contrast'

describe('contrastRatio', () => {
  it('白と黒は 21 になる', () => {
    expect(contrastRatio('#ffffff', '#000000')).toBeCloseTo(21, 5)
  })

  it('同じ色は 1 になる', () => {
    expect(contrastRatio('#8b3fe0', '#8b3fe0')).toBeCloseTo(1, 5)
  })

  it('色の順番を入れ替えても同じ値になる', () => {
    expect(contrastRatio('#100d16', '#ece8f4')).toBeCloseTo(contrastRatio('#ece8f4', '#100d16'), 5)
  })

  it('大文字の16進数も読める', () => {
    expect(contrastRatio('#FFFFFF', '#000000')).toBeCloseTo(21, 5)
  })

  it('#rrggbb の形でない色はエラーにする', () => {
    expect(() => contrastRatio('red', '#000000')).toThrow()
  })
})
