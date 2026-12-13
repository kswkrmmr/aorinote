import { render, screen } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { MemoryRouter, Route, Routes } from 'react-router-dom'
import { beforeEach, describe, expect, it, vi } from 'vitest'
import RoomDetailPage from './RoomDetailPage'

// Action Cable は実際には接続しない
vi.mock('@/lib/cable', () => ({
  createCableConsumer: () => ({
    subscriptions: { create: () => ({ unsubscribe: () => {} }) },
    disconnect: () => {},
  }),
}))

function jsonResponse(body, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json' },
  })
}

// API をパスごとにモックする。外部 API には一切つながない
function mockApi(handlers) {
  return vi.spyOn(globalThis, 'fetch').mockImplementation(async (url, options = {}) => {
    const path = new URL(url).pathname
    const key = `${options.method || 'GET'} ${path}`
    const handler = handlers[key]
    if (!handler) throw new Error(`想定していないリクエスト: ${key}`)
    return handler(options)
  })
}

function renderRoom() {
  return render(
    <MemoryRouter initialEntries={['/rooms/1']}>
      <Routes>
        <Route path="/rooms/:id" element={<RoomDetailPage />} />
      </Routes>
    </MemoryRouter>,
  )
}

describe('RoomDetailPage', () => {
  beforeEach(() => {
    localStorage.setItem('aorinote_token', 'test-token')
  })

  it('自分と相手のメッセージを表示する', async () => {
    mockApi({
      'GET /api/me': () => jsonResponse({ id: 1, nickname: 'じぶん', login_id: 'jibun' }),
      'GET /api/rooms/1': () =>
        jsonResponse({ id: 1, partner_display_name: 'あいて', awaiting_partner: false }),
      'GET /api/rooms/1/messages': () =>
        jsonResponse([
          { id: 10, user_id: 1, original_body: '原文', translated_body: '煽り済みの文' },
          { id: 11, user_id: 2, original_body: '原文2', translated_body: '煽り返しの文' },
        ]),
    })

    renderRoom()

    expect(await screen.findByText('あいてとのルーム')).toBeInTheDocument()
    expect(await screen.findByText('煽り済みの文')).toBeInTheDocument()
    expect(screen.getByText('煽り返しの文')).toBeInTheDocument()
  })

  it('煽り変換の結果を編集してから送信できる', async () => {
    const user = userEvent.setup()
    const fetchMock = mockApi({
      'GET /api/me': () => jsonResponse({ id: 1, nickname: 'じぶん', login_id: 'jibun' }),
      'GET /api/rooms/1': () =>
        jsonResponse({ id: 1, partner_display_name: 'あいて', awaiting_partner: false }),
      'GET /api/rooms/1/messages': () => jsonResponse([]),
      'POST /api/rooms/1/messages/preview': () =>
        jsonResponse({ translated_body: 'え、洗い物まだなの？' }),
      'POST /api/rooms/1/messages': (options) => {
        const { message } = JSON.parse(options.body)
        return jsonResponse({ id: 20, user_id: 1, ...message }, 201)
      },
    })

    renderRoom()

    await user.type(await screen.findByLabelText('メッセージを送る'), '洗い物しておいて')
    await user.click(screen.getByRole('button', { name: 'AIに煽ってもらう' }))

    const translated = await screen.findByLabelText('煽り変換の結果（編集できます）')
    expect(translated).toHaveValue('え、洗い物まだなの？')

    await user.type(translated, 'ｗ')
    await user.click(screen.getByRole('button', { name: '送信する' }))

    expect(await screen.findByText('え、洗い物まだなの？ｗ')).toBeInTheDocument()
    const sendCall = fetchMock.mock.calls.find(
      ([url, options]) => url.endsWith('/api/rooms/1/messages') && options?.method === 'POST',
    )
    expect(JSON.parse(sendCall[1].body)).toEqual({
      message: { original_body: '洗い物しておいて', translated_body: 'え、洗い物まだなの？ｗ' },
    })
  })

  it('煽りキャラの初期値は「ふつう」で、そのまま変換すると character に standard が入る', async () => {
    const user = userEvent.setup()
    const fetchMock = mockApi({
      'GET /api/me': () => jsonResponse({ id: 1, nickname: 'じぶん', login_id: 'jibun' }),
      'GET /api/rooms/1': () =>
        jsonResponse({ id: 1, partner_display_name: 'あいて', awaiting_partner: false }),
      'GET /api/rooms/1/messages': () => jsonResponse([]),
      'POST /api/rooms/1/messages/preview': () => jsonResponse({ translated_body: '煽り済み' }),
    })

    renderRoom()

    const select = await screen.findByLabelText('煽りキャラ')
    expect(select).toHaveDisplayValue('ふつう')

    await user.type(screen.getByLabelText('メッセージを送る'), '洗い物しておいて')
    await user.click(screen.getByRole('button', { name: 'AIに煽ってもらう' }))
    await screen.findByLabelText('煽り変換の結果（編集できます）')

    const previewCall = fetchMock.mock.calls.find(([url]) => url.endsWith('/messages/preview'))
    expect(JSON.parse(previewCall[1].body)).toEqual({
      message: { original_body: '洗い物しておいて', character: 'standard' },
    })
  })

  it('キャラを選んで変換すると preview のリクエストに character が入り、送信後も選んだキャラが残る', async () => {
    const user = userEvent.setup()
    const fetchMock = mockApi({
      'GET /api/me': () => jsonResponse({ id: 1, nickname: 'じぶん', login_id: 'jibun' }),
      'GET /api/rooms/1': () =>
        jsonResponse({ id: 1, partner_display_name: 'あいて', awaiting_partner: false }),
      'GET /api/rooms/1/messages': () => jsonResponse([]),
      'POST /api/rooms/1/messages/preview': () =>
        jsonResponse({ translated_body: 'あらあら、洗い物もまだですの？' }),
      'POST /api/rooms/1/messages': (options) => {
        const { message } = JSON.parse(options.body)
        return jsonResponse({ id: 20, user_id: 1, ...message }, 201)
      },
    })

    renderRoom()

    const select = await screen.findByLabelText('煽りキャラ')
    expect(screen.getAllByRole('option').map((option) => option.textContent)).toEqual([
      'ふつう',
      'ヤンキー',
      'お嬢様',
      '無礼な執事',
      '論破したがりさん',
    ])
    await user.selectOptions(select, 'お嬢様')
    await user.type(screen.getByLabelText('メッセージを送る'), '洗い物しておいて')
    await user.click(screen.getByRole('button', { name: 'AIに煽ってもらう' }))
    await screen.findByLabelText('煽り変換の結果（編集できます）')

    const previewCall = fetchMock.mock.calls.find(([url]) => url.endsWith('/messages/preview'))
    expect(JSON.parse(previewCall[1].body)).toEqual({
      message: { original_body: '洗い物しておいて', character: 'ojousama' },
    })

    await user.click(screen.getByRole('button', { name: '送信する' }))
    expect(await screen.findByText('あらあら、洗い物もまだですの？')).toBeInTheDocument()
    expect(await screen.findByLabelText('煽りキャラ')).toHaveDisplayValue('お嬢様')
  })

  it('AI変換に失敗したらエラーを表示する', async () => {
    const user = userEvent.setup()
    mockApi({
      'GET /api/me': () => jsonResponse({ id: 1, nickname: 'じぶん', login_id: 'jibun' }),
      'GET /api/rooms/1': () =>
        jsonResponse({ id: 1, partner_display_name: 'あいて', awaiting_partner: false }),
      'GET /api/rooms/1/messages': () => jsonResponse([]),
      'POST /api/rooms/1/messages/preview': () =>
        jsonResponse({ errors: ['AI変換に失敗しました。もう一度お試しください。'] }, 502),
    })

    renderRoom()

    await user.type(await screen.findByLabelText('メッセージを送る'), 'テスト')
    await user.click(screen.getByRole('button', { name: 'AIに煽ってもらう' }))

    expect(
      await screen.findByText('AI変換に失敗しました。もう一度お試しください。'),
    ).toBeInTheDocument()
  })
})
