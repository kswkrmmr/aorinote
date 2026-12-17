// 煽りキャラの一覧（キーと表示名）。口調の指示はバックエンドの MessageTranslator::CHARACTERS にある
export const ROAST_CHARACTERS = [
  { key: 'standard', name: 'ふつう' },
  { key: 'yankee', name: 'ヤンキー' },
  { key: 'ojousama', name: 'お嬢様' },
  { key: 'rude_butler', name: '無礼な執事' },
  { key: 'ronpa', name: '論破したがりさん' },
]

export const DEFAULT_ROAST_CHARACTER = 'standard'

// お試し画面の相手役（AI）のキャラを決める
export function pickRandomCharacter() {
  return ROAST_CHARACTERS[Math.floor(Math.random() * ROAST_CHARACTERS.length)]
}
