import { render, screen, waitFor } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { MemoryRouter } from 'react-router-dom'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import TrialPage from './TrialPage'

function jsonResponse(body, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json' },
  })
}

// 変換は「煽り：（原文）」、返信は「返信N」を返す。reply を渡すと返信だけ差し替えられる
function mockTrialApi({ reply } = {}) {
  let replyCount = 0
  return vi.spyOn(globalThis, 'fetch').mockImplementation(async (url, options) => {
    const path = new URL(url).pathname
    if (path === '/api/trial/preview') {
      const { message } = JSON.parse(options.body)
      return jsonResponse({ translated_body: `煽り：${message.original_body}` })
    }
    if (path === '/api/trial/reply') {
      replyCount += 1
      return reply ? reply(replyCount) : jsonResponse({ body: `返信${replyCount}` })
    }
    throw new Error(`想定していないリクエスト: ${path}`)
  })
}

function requestBodies(fetchMock, path) {
  return fetchMock.mock.calls
    .filter(([url]) => url.endsWith(path))
    .map(([, options]) => JSON.parse(options.body))
}

function renderTrial() {
  return render(
    <MemoryRouter>
      <TrialPage />
    </MemoryRouter>,
  )
}

async function send(user, text) {
  await user.type(screen.getByLabelText('メッセージを送る'), text)
  await user.click(screen.getByRole('button', { name: 'AIに煽ってもらう' }))
  await user.click(await screen.findByRole('button', { name: '送信する' }))
}

describe('TrialPage', () => {
  let user

  beforeEach(() => {
    user = userEvent.setup()
  })

  afterEach(() => {
    vi.restoreAllMocks()
  })

  it('未ログインのまま、変換して編集して送信すると AI の返信が届く', async () => {
    const fetchMock = mockTrialApi()
    renderTrial()

    expect(screen.getByText('会話は保存されません。ページを閉じると消えます')).toBeInTheDocument()
    expect(screen.getByText('あと10回')).toBeInTheDocument()
    const input = screen.getByLabelText('メッセージを送る')
    expect(input).toHaveAttribute('maxlength', '200')

    await user.selectOptions(screen.getByLabelText('煽りキャラ'), 'ヤンキー')
    await user.type(input, '洗い物して')
    await user.click(screen.getByRole('button', { name: 'AIに煽ってもらう' }))

    const translated = await screen.findByLabelText('煽り変換の結果（編集できます）')
    expect(translated).toHaveValue('煽り：洗い物して')
    expect(translated).toHaveAttribute('maxlength', '500')
    await user.type(translated, 'ｗ')
    await user.click(screen.getByRole('button', { name: '送信する' }))

    expect(await screen.findByText('煽り：洗い物してｗ')).toBeInTheDocument()
    expect(await screen.findByText('返信1')).toBeInTheDocument()
    expect(screen.getByText('あと9回')).toBeInTheDocument()
    expect(requestBodies(fetchMock, '/api/trial/preview')).toEqual([
      { message: { original_body: '洗い物して', character: 'yankee' } },
    ])
    expect(localStorage).toHaveLength(0)
  })

  it('AI のキャラはランダムに決まり、会話の間は変わらない。会話は古い順に送る', async () => {
    const random = vi.spyOn(Math, 'random').mockReturnValue(0.5)
    const fetchMock = mockTrialApi()
    renderTrial()

    expect(screen.getByText('お相手：AIさん（お嬢様）')).toBeInTheDocument()
    random.mockReturnValue(0.99)

    await send(user, '一')
    await screen.findByText('返信1')
    await send(user, '二')
    await screen.findByText('返信2')

    expect(screen.getByText('お相手：AIさん（お嬢様）')).toBeInTheDocument()
    expect(requestBodies(fetchMock, '/api/trial/reply')).toEqual([
      { character: 'ojousama', messages: [{ role: 'user', body: '煽り：一' }] },
      {
        character: 'ojousama',
        messages: [
          { role: 'user', body: '煽り：一' },
          { role: 'partner', body: '返信1' },
          { role: 'user', body: '煽り：二' },
        ],
      },
    ])
  })

  it('乱数しだいで別のキャラになる', () => {
    vi.spyOn(Math, 'random').mockReturnValue(0.99)
    renderTrial()

    expect(screen.getByText('お相手：AIさん（論破したがりさん）')).toBeInTheDocument()
  })

  it('返信を待つ間は返信中と表示し、次を送れない', async () => {
    let finishReply
    mockTrialApi({
      reply: () =>
        new Promise((resolve) => {
          finishReply = () => resolve(jsonResponse({ body: 'お待たせ' }))
        }),
    })
    renderTrial()

    await send(user, 'テスト')

    expect(await screen.findByText('AIさんが返信中...')).toBeInTheDocument()
    expect(screen.getByRole('button', { name: 'AIに煽ってもらう' })).toBeDisabled()

    finishReply()

    expect(await screen.findByText('お待たせ')).toBeInTheDocument()
    expect(screen.queryByText('AIさんが返信中...')).not.toBeInTheDocument()
    expect(screen.getByRole('button', { name: 'AIに煽ってもらう' })).toBeEnabled()
  })

  it('返信に失敗したら、残り回数を減らさずに返信だけをやり直せる', async () => {
    const fetchMock = mockTrialApi({
      reply: (count) =>
        count === 1
          ? jsonResponse({ errors: ['AIの返信に失敗しました。もう一度お試しください。'] }, 502)
          : jsonResponse({ body: 'やっと返信' }),
    })
    renderTrial()

    await send(user, 'テスト')

    expect(
      await screen.findByText('AIの返信に失敗しました。もう一度お試しください。'),
    ).toBeInTheDocument()
    expect(screen.getByText('あと9回')).toBeInTheDocument()
    expect(screen.getByRole('button', { name: 'AIに煽ってもらう' })).toBeDisabled()

    await user.click(screen.getByRole('button', { name: 'もう一度返信をもらう' }))

    expect(await screen.findByText('やっと返信')).toBeInTheDocument()
    expect(screen.getByText('あと9回')).toBeInTheDocument()
    expect(screen.queryByRole('button', { name: 'もう一度返信をもらう' })).not.toBeInTheDocument()
    const [first, second] = requestBodies(fetchMock, '/api/trial/reply')
    expect(second).toEqual(first)
  })

  it('変換に失敗したらエラーを表示する', async () => {
    vi.spyOn(globalThis, 'fetch').mockImplementation(async () =>
      jsonResponse({ errors: ['AI変換に失敗しました。もう一度お試しください。'] }, 502),
    )
    renderTrial()

    await user.type(screen.getByLabelText('メッセージを送る'), 'テスト')
    await user.click(screen.getByRole('button', { name: 'AIに煽ってもらう' }))

    expect(
      await screen.findByText('AI変換に失敗しました。もう一度お試しください。'),
    ).toBeInTheDocument()
    expect(screen.getByText('あと10回')).toBeInTheDocument()
  })

  it('イライラボタンを押すと自分の回数だけが増え、API は呼ばない', async () => {
    const fetchMock = mockTrialApi()
    renderTrial()

    expect(screen.getByText('あなたのイライラ：0回')).toBeInTheDocument()
    await user.click(screen.getByRole('button', { name: 'イライラ' }))
    await user.click(screen.getByRole('button', { name: 'イライラ' }))

    expect(screen.getByText('あなたのイライラ：2回')).toBeInTheDocument()
    expect(screen.queryByText(/AIさんのイライラ/)).not.toBeInTheDocument()
    expect(fetchMock).not.toHaveBeenCalled()
  })

  it('10往復すると入力欄が消え、新規登録へ案内する', async () => {
    mockTrialApi()
    renderTrial()

    for (let count = 1; count <= 10; count += 1) {
      expect(screen.queryByText(/お試しはここまでです/)).not.toBeInTheDocument()
      await send(user, 'あ')
      await screen.findByText(`返信${count}`)
    }

    await waitFor(() => expect(screen.queryByLabelText('メッセージを送る')).not.toBeInTheDocument())
    expect(
      screen.getByText('お試しはここまでです。仲の良い相手とやってみませんか？'),
    ).toBeInTheDocument()
    expect(screen.getByRole('link', { name: '新規登録する' })).toHaveAttribute('href', '/signup')
  })
})
