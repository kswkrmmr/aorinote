import { useEffect, useRef, useState } from 'react'
import { Link } from 'react-router-dom'
import Header from '@/components/Header'
import { Button, buttonVariants } from '@/components/ui/button'
import { Label } from '@/components/ui/label'
import { Textarea } from '@/components/ui/textarea'
import { apiFetch, readJson } from '@/lib/api'
import {
  DEFAULT_ROAST_CHARACTER,
  ROAST_CHARACTERS,
  pickRandomCharacter,
} from '@/lib/roastCharacters'
import aiCharacter from '@/assets/ai-character.png'

const MAX_TURNS = 10
const ORIGINAL_BODY_MAX_LENGTH = 200
const TRANSLATED_BODY_MAX_LENGTH = 500

function ErrorList({ errors }) {
  if (errors.length === 0) return null

  return (
    <ul className="form-errors">
      {errors.map((error) => (
        <li key={error}>{error}</li>
      ))}
    </ul>
  )
}

// ログインせずに AI を相手に試す画面。会話も回数もこの画面の中だけで持ち、どこにも保存しない
function TrialPage() {
  const [partner] = useState(pickRandomCharacter)
  const [messages, setMessages] = useState([])
  const [originalBody, setOriginalBody] = useState('')
  const [translatedBody, setTranslatedBody] = useState(null)
  const [character, setCharacter] = useState(DEFAULT_ROAST_CHARACTER)
  const [translating, setTranslating] = useState(false)
  const [errors, setErrors] = useState([])
  const [replying, setReplying] = useState(false)
  const [replyErrors, setReplyErrors] = useState([])
  const [irritationCount, setIrritationCount] = useState(0)
  const messageListBottomRef = useRef(null)

  const remaining = MAX_TURNS - messages.filter((message) => message.role === 'user').length
  // 最後が自分のメッセージなら、AI の返信がまだ届いていない（返信中か、返信に失敗した）
  const awaitingReply = messages.at(-1)?.role === 'user'
  const finished = remaining === 0 && !awaitingReply

  useEffect(() => {
    messageListBottomRef.current?.scrollIntoView?.()
  }, [messages])

  async function handlePreview(event) {
    event.preventDefault()
    setTranslating(true)
    setErrors([])

    try {
      const response = await apiFetch('/api/trial/preview', {
        method: 'POST',
        body: { message: { original_body: originalBody, character } },
        auth: false,
      })
      const data = await readJson(response)

      if (!response.ok || !data?.translated_body) {
        setErrors(data?.errors || ['変換に失敗しました'])
        return
      }

      setTranslatedBody(data.translated_body.slice(0, TRANSLATED_BODY_MAX_LENGTH))
    } catch {
      setErrors(['通信エラーが発生しました'])
    } finally {
      setTranslating(false)
    }
  }

  async function requestReply(conversation) {
    setReplying(true)
    setReplyErrors([])

    try {
      const response = await apiFetch('/api/trial/reply', {
        method: 'POST',
        body: { character: partner.key, messages: conversation },
        auth: false,
      })
      const data = await readJson(response)

      if (!response.ok || !data?.body) {
        setReplyErrors(data?.errors || ['返信を受け取れませんでした'])
        return
      }

      setMessages([...conversation, { role: 'partner', body: data.body }])
    } catch {
      setReplyErrors(['通信エラーが発生しました'])
    } finally {
      setReplying(false)
    }
  }

  function handleSend(event) {
    event.preventDefault()
    const conversation = [...messages, { role: 'user', body: translatedBody }]
    setMessages(conversation)
    setOriginalBody('')
    setTranslatedBody(null)
    requestReply(conversation)
  }

  return (
    <>
      <Header />
      <main className="signup-page">
        <h1>お試しルーム</h1>
        <p>お相手：AIさん（{partner.name}）</p>
        <p className="form-hint">会話は保存されません。ページを閉じると消えます</p>

        <section className="irritation" aria-label="イライラ">
          <p>あなたのイライラ：{irritationCount}回</p>
          <Button
            type="button"
            variant="destructive"
            onClick={() => setIrritationCount((count) => count + 1)}
          >
            イライラ
          </Button>
        </section>

        {messages.length > 0 && (
          <ul className="message-list">
            {messages.map((message, index) => {
              const side = message.role === 'user' ? 'self' : 'partner'
              return (
                <li key={index} className={`message-row message-row-${side}`}>
                  <span className={`message-bubble message-bubble-${side}`}>{message.body}</span>
                </li>
              )
            })}
            <li ref={messageListBottomRef} />
          </ul>
        )}

        {replying && <p role="status">AIさんが返信中...</p>}

        {awaitingReply && !replying && (
          <>
            <ErrorList errors={replyErrors} />
            <Button type="button" onClick={() => requestReply(messages)}>
              もう一度返信をもらう
            </Button>
          </>
        )}

        {finished ? (
          <>
            <p>お試しはここまでです。仲の良い相手とやってみませんか？</p>
            <Link to="/signup" className={buttonVariants()}>
              新規登録する
            </Link>
          </>
        ) : (
          <>
            <p className="form-hint">あと{remaining}回</p>
            {translatedBody === null ? (
              <form onSubmit={handlePreview} className="signup-form message-form">
                <div className="form-field">
                  <div className="ai-character-row">
                    <img
                      src={aiCharacter}
                      alt="AI"
                      className={translating ? 'ai-character ai-character-active' : 'ai-character'}
                    />
                    <Label htmlFor="originalBody">メッセージを送る</Label>
                  </div>
                  <Textarea
                    id="originalBody"
                    value={originalBody}
                    onChange={(event) => setOriginalBody(event.target.value)}
                    maxLength={ORIGINAL_BODY_MAX_LENGTH}
                    required
                  />
                </div>
                <div className="form-field">
                  <Label htmlFor="roastCharacter">煽りキャラ</Label>
                  <select
                    id="roastCharacter"
                    value={character}
                    onChange={(event) => setCharacter(event.target.value)}
                    className="h-8 w-full rounded-lg border border-input bg-transparent px-2.5 text-base outline-none focus-visible:border-ring focus-visible:ring-3 focus-visible:ring-ring/50 md:text-sm"
                  >
                    {ROAST_CHARACTERS.map(({ key, name }) => (
                      <option key={key} value={key}>
                        {name}
                      </option>
                    ))}
                  </select>
                </div>
                <ErrorList errors={errors} />
                <Button type="submit" disabled={translating || awaitingReply}>
                  {translating ? '煽り中...' : 'AIに煽ってもらう'}
                </Button>
              </form>
            ) : (
              <form onSubmit={handleSend} className="signup-form message-form">
                <div className="form-field">
                  <div className="ai-character-row">
                    <img src={aiCharacter} alt="AI" className="ai-character" />
                    <Label htmlFor="translatedBody">煽り変換の結果（編集できます）</Label>
                  </div>
                  <Textarea
                    id="translatedBody"
                    value={translatedBody}
                    onChange={(event) => setTranslatedBody(event.target.value)}
                    maxLength={TRANSLATED_BODY_MAX_LENGTH}
                    required
                  />
                </div>
                <div className="message-review-actions">
                  <Button type="submit" disabled={translatedBody.trim() === ''}>
                    送信する
                  </Button>
                  <Button type="button" variant="outline" onClick={() => setTranslatedBody(null)}>
                    変換前に戻す
                  </Button>
                </div>
              </form>
            )}
          </>
        )}
      </main>
    </>
  )
}

export default TrialPage
