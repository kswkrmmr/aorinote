import { afterEach, describe, expect, it, vi } from 'vitest'
import { DEFAULT_ROAST_CHARACTER, ROAST_CHARACTERS, pickRandomCharacter } from './roastCharacters'

describe('煽りキャラの一覧', () => {
  afterEach(() => {
    vi.restoreAllMocks()
  })

  it('ヤンキー・お嬢様・冷たい執事・屁理屈さんの4つで、「ふつう」はない', () => {
    expect(ROAST_CHARACTERS).toEqual([
      { key: 'yankee', name: 'ヤンキー' },
      { key: 'ojousama', name: 'お嬢様' },
      { key: 'rude_butler', name: '冷たい執事' },
      { key: 'ronpa', name: '屁理屈さん' },
    ])
  })

  it('最初に選ばれているキャラはヤンキー', () => {
    expect(DEFAULT_ROAST_CHARACTER).toBe('yankee')
  })

  it('お試しの相手役は4つのキャラから選ばれる', () => {
    const picked = [0, 0.25, 0.5, 0.99].map((value) => {
      vi.spyOn(Math, 'random').mockReturnValue(value)
      return pickRandomCharacter().key
    })

    expect(picked).toEqual(['yankee', 'ojousama', 'rude_butler', 'ronpa'])
  })
})
