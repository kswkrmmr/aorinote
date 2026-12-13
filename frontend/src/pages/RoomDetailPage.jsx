import { useEffect, useRef, useState } from 'react'
import { Link, useNavigate, useParams } from 'react-router-dom'
import EmptyState from '@/components/EmptyState'
import Header from '@/components/Header'
import { Button, buttonVariants } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { Textarea } from '@/components/ui/textarea'
import { createCableConsumer } from '@/lib/cable'
import { getToken } from '@/lib/auth'
import { useApi, readJson } from '@/lib/api'
import { buildInvitationMessage } from '@/lib/invitation'
import { copyText } from '@/lib/clipboard'
import { DEFAULT_ROAST_CHARACTER, ROAST_CHARACTERS } from '@/lib/roastCharacters'
import aiCharacter from '@/assets/ai-character.png'

// ルーム＝相手との1つのチャット。呼び名の変更・招待・メッセージのやり取りをこの画面で行う
function RoomDetailPage() {
  const { id } = useParams()
  const navigate = useNavigate()
  const api = useApi()
  const [room, setRoom] = useState(null)
  const [notFound, setNotFound] = useState(false)
  const [currentUserId, setCurrentUserId] = useState(null)
  const [messages, setMessages] = useState(null)

  const [editingName, setEditingName] = useState(false)
  const [displayName, setDisplayName] = useState('')
  const [savingName, setSavingName] = useState(false)
  const [nameErrors, setNameErrors] = useState([])

  const [invitationMessage, setInvitationMessage] = useState(null)
  const [issuing, setIssuing] = useState(false)
  const [copied, setCopied] = useState(false)
  const [copyFailed, setCopyFailed] = useState(false)
  const [invitationErrors, setInvitationErrors] = useState([])

  const [originalBody, setOriginalBody] = useState('')
  const [character, setCharacter] = useState(DEFAULT_ROAST_CHARACTER)
  const [translatedBody, setTranslatedBody] = useState(null)
  const [errors, setErrors] = useState([])
  const [translating, setTranslating] = useState(false)
  const [sending, setSending] = useState(false)
  const [myIrritationCount, setMyIrritationCount] = useState(0)
  const [partnerIrritationCount, setPartnerIrritationCount] = useState(0)
  const [irritationErrors, setIrritationErrors] = useState([])
  const currentUserIdRef = useRef(null)
  const messageListBottomRef = useRef(null)

  useEffect(() => {
    messageListBottomRef.current?.scrollIntoView?.()
  }, [messages])

  useEffect(() => {
    const token = getToken()
    if (!token) {
      navigate('/login')
      return
    }

    api('/api/me')
      .then((response) => (response?.ok ? response.json() : null))
      .then((data) => {
        if (data) {
          setCurrentUserId(data.id)
          currentUserIdRef.current = data.id
        }
      })

    api(`/api/rooms/${id}`)
      .then((response) => {
        if (!response) return null

        if (response.status === 404) {
          setNotFound(true)
          return null
        }
        return response.json()
      })
      .then((data) => {
        if (data) {
          setRoom(data)
          setMyIrritationCount(data.my_irritation_count ?? 0)
          setPartnerIrritationCount(data.partner_irritation_count ?? 0)
        }
      })

    api(`/api/rooms/${id}/messages`)
      .then((response) => (response?.ok ? response.json() : null))
      .then((data) => {
        if (data) {
          setMessages(data)
        }
      })
  }, [api, id, navigate])

  useEffect(() => {
    const token = getToken()
    if (!token) {
      return
    }

    const consumer = createCableConsumer(token)
    const subscription = consumer.subscriptions.create(
      { channel: 'MessagesChannel', room_id: id },
      { received: (data) => handleReceived(data) },
    )

    return () => {
      subscription.unsubscribe()
      consumer.disconnect()
    }
  }, [id])

  // 配信は type で振り分ける。type のないものは（以前からの）メッセージとして扱う
  function handleReceived(data) {
    if (data.type === 'irritation') {
      applyIrritationCount(data)
      return
    }
    appendMessage(data)
  }

  // 回数は増えるだけなので、届く順番が前後しても大きい方を採る
  function applyIrritationCount({ user_id: userId, count }) {
    const setCount =
      userId === currentUserIdRef.current ? setMyIrritationCount : setPartnerIrritationCount
    setCount((prevCount) => Math.max(prevCount, count))
  }

  async function handleIrritate() {
    setIrritationErrors([])

    try {
      const response = await api(`/api/rooms/${id}/irritations`, { method: 'POST' })
      if (!response) return

      const data = await readJson(response)

      if (!response.ok) {
        setIrritationErrors(data?.errors || ['イライラを記録できませんでした'])
        return
      }

      setMyIrritationCount((prevCount) => Math.max(prevCount, data.count))
    } catch {
      setIrritationErrors(['通信エラーが発生しました'])
    }
  }

  function appendMessage(newMessage) {
    setMessages((prevMessages) => {
      const currentMessages = prevMessages || []
      return currentMessages.some((message) => message.id === newMessage.id)
        ? currentMessages
        : [...currentMessages, newMessage]
    })
  }

  function startEditingName() {
    setDisplayName(room.partner_display_name)
    setNameErrors([])
    setEditingName(true)
  }

  async function handleSaveName(event) {
    event.preventDefault()
    setSavingName(true)
    setNameErrors([])

    try {
      const response = await api(`/api/rooms/${id}`, {
        method: 'PATCH',
        body: { room: { partner_display_name: displayName } },
      })
      if (!response) return

      const data = await readJson(response)

      if (!response.ok) {
        setNameErrors(data?.errors || [`変更に失敗しました（エラー ${response.status}）`])
        return
      }

      setRoom(data)
      setEditingName(false)
    } catch {
      setNameErrors(['通信エラーが発生しました'])
    } finally {
      setSavingName(false)
    }
  }

  async function handleIssueInvitation() {
    setIssuing(true)
    setInvitationErrors([])
    setCopied(false)
    setCopyFailed(false)

    try {
      const response = await api(`/api/rooms/${id}/invitations`, { method: 'POST' })
      if (!response) return

      const data = await response.json()

      if (response.ok) {
        const url = `${window.location.origin}/invitations/${data.token}`
        setInvitationMessage(buildInvitationMessage(url))
      } else {
        setInvitationErrors(data.errors || ['招待URLの発行に失敗しました'])
      }
    } catch {
      setInvitationErrors(['通信エラーが発生しました'])
    } finally {
      setIssuing(false)
    }
  }

  async function handleCopy() {
    const succeeded = await copyText(invitationMessage)
    setCopied(succeeded)
    setCopyFailed(!succeeded)
  }

  async function handlePreview(event) {
    event.preventDefault()
    setTranslating(true)
    setErrors([])

    try {
      const response = await api(`/api/rooms/${id}/messages/preview`, {
        method: 'POST',
        body: { message: { original_body: originalBody, character } },
      })
      if (!response) return

      const data = await readJson(response)

      if (!response.ok) {
        setErrors(data?.errors || ['変換に失敗しました'])
        return
      }

      setTranslatedBody(data.translated_body)
    } catch {
      setErrors(['通信エラーが発生しました'])
    } finally {
      setTranslating(false)
    }
  }

  function handleBackToCompose() {
    setTranslatedBody(null)
    setErrors([])
  }

  async function handleSendMessage(event) {
    event.preventDefault()
    setErrors([])
    setSending(true)

    try {
      const response = await api(`/api/rooms/${id}/messages`, {
        method: 'POST',
        body: { message: { original_body: originalBody, translated_body: translatedBody } },
      })
      if (!response) return

      const data = await readJson(response)

      if (!response.ok) {
        setErrors(data?.errors || ['送信に失敗しました'])
        return
      }

      appendMessage(data)
      setOriginalBody('')
      setTranslatedBody(null)
    } catch {
      setErrors(['通信エラーが発生しました'])
    } finally {
      setSending(false)
    }
  }

  if (notFound) {
    return (
      <>
        <Header />
        <main className="signup-page">
          <h1>ルームが見つかりません</h1>
          <Link to="/rooms" className={buttonVariants()}>
            ルーム一覧へ
          </Link>
        </main>
      </>
    )
  }

  return (
    <>
      <Header />
      <main className="signup-page">
        {room && <h1>{room.partner_display_name}とのルーム</h1>}

        {room && !editingName && (
          <Button variant="outline" onClick={startEditingName}>
            呼び名を変更する
          </Button>
        )}

        {room && editingName && (
          <form onSubmit={handleSaveName} className="signup-form">
            <div className="form-field">
              <Label htmlFor="partnerDisplayName">相手の呼び方</Label>
              <Input
                id="partnerDisplayName"
                type="text"
                value={displayName}
                onChange={(event) => setDisplayName(event.target.value)}
                required
              />
              <p className="form-hint">相手には表示されません</p>
            </div>
            {nameErrors.length > 0 && (
              <ul className="form-errors">
                {nameErrors.map((error) => (
                  <li key={error}>{error}</li>
                ))}
              </ul>
            )}
            <div className="message-review-actions">
              <Button type="submit" disabled={savingName}>
                {savingName ? '保存中...' : '保存する'}
              </Button>
              <Button type="button" variant="outline" onClick={() => setEditingName(false)}>
                キャンセル
              </Button>
            </div>
          </form>
        )}

        {room?.awaiting_partner && (
          <>
            <p className="form-hint">まだ相手が参加していません。招待URLを発行して送りましょう。</p>
            <Button onClick={handleIssueInvitation} disabled={issuing}>
              {issuing ? '発行中...' : '招待URLを発行する'}
            </Button>

            {invitationErrors.length > 0 && (
              <ul className="form-errors">
                {invitationErrors.map((error) => (
                  <li key={error}>{error}</li>
                ))}
              </ul>
            )}

            {invitationMessage && (
              <div className="invitation-url">
                <p className="invitation-message">{invitationMessage}</p>
                <div className="invitation-actions">
                  <Button variant="outline" onClick={handleCopy}>
                    {copied ? 'コピーしました' : 'コピー'}
                  </Button>
                </div>
                {copyFailed && (
                  <p className="form-hint">
                    コピーできませんでした。上のメッセージを選択してコピーしてください。
                  </p>
                )}
              </div>
            )}
          </>
        )}

        {room && (
          <section className="irritation" aria-label="イライラ">
            <p>あなたのイライラ：{myIrritationCount}回</p>
            <p>
              {room.partner_display_name}のイライラ：{partnerIrritationCount}回
            </p>
            <Button type="button" variant="destructive" onClick={handleIrritate}>
              イライラ
            </Button>
            {irritationErrors.length > 0 && (
              <ul className="form-errors">
                {irritationErrors.map((error) => (
                  <li key={error}>{error}</li>
                ))}
              </ul>
            )}
          </section>
        )}

        {messages && messages.length === 0 && <EmptyState>まだメッセージはありません。</EmptyState>}

        {messages && messages.length > 0 && (
          <ul className="message-list">
            {messages.map((message) => {
              const isSelf = message.user_id === currentUserId
              return (
                <li
                  key={message.id}
                  className={
                    isSelf ? 'message-row message-row-self' : 'message-row message-row-partner'
                  }
                >
                  <span
                    className={
                      isSelf
                        ? 'message-bubble message-bubble-self'
                        : 'message-bubble message-bubble-partner'
                    }
                  >
                    {message.translated_body}
                  </span>
                </li>
              )
            })}
            <li ref={messageListBottomRef} />
          </ul>
        )}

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
            {errors.length > 0 && (
              <ul className="form-errors">
                {errors.map((error) => (
                  <li key={error}>{error}</li>
                ))}
              </ul>
            )}
            <Button type="submit" disabled={translating}>
              {translating ? '煽り中...' : 'AIに煽ってもらう'}
            </Button>
          </form>
        ) : (
          <form onSubmit={handleSendMessage} className="signup-form message-form">
            <div className="form-field">
              <div className="ai-character-row">
                <img src={aiCharacter} alt="AI" className="ai-character" />
                <Label htmlFor="translatedBody">煽り変換の結果（編集できます）</Label>
              </div>
              <Textarea
                id="translatedBody"
                value={translatedBody}
                onChange={(event) => setTranslatedBody(event.target.value)}
                required
              />
            </div>
            {errors.length > 0 && (
              <ul className="form-errors">
                {errors.map((error) => (
                  <li key={error}>{error}</li>
                ))}
              </ul>
            )}
            <div className="message-review-actions">
              <Button type="submit" disabled={sending}>
                {sending ? '送信中...' : '送信する'}
              </Button>
              <Button
                type="button"
                variant="outline"
                onClick={handleBackToCompose}
                disabled={sending}
              >
                変換前に戻す
              </Button>
            </div>
          </form>
        )}

        <Link to="/rooms" className={buttonVariants({ variant: 'outline' })}>
          ルーム一覧へ戻る
        </Link>
      </main>
    </>
  )
}

export default RoomDetailPage
