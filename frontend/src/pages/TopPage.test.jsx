import { render, screen } from '@testing-library/react'
import { MemoryRouter } from 'react-router-dom'
import { describe, expect, it, vi } from 'vitest'
import TopPage from './TopPage'

const NOTICE = '仲の良い相手と、ネタとして楽しんでください。本気のケンカには使わないでね。'

function jsonResponse(body, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json' },
  })
}

function renderTop() {
  return render(
    <MemoryRouter>
      <TopPage />
    </MemoryRouter>,
  )
}

describe('TopPage', () => {
  it('トップ画像（OGP 画像）が表示される', () => {
    renderTop()

    expect(screen.getByRole('img', { name: 'あおりのて' })).toHaveAttribute('src', '/ogp.jpg')
  })

  it('未ログインのとき注意書きが表示される', () => {
    const fetchMock = vi.spyOn(globalThis, 'fetch')

    renderTop()

    expect(screen.getByText(NOTICE)).toBeInTheDocument()
    expect(fetchMock).not.toHaveBeenCalled()
  })

  it('ログイン済みのときも注意書きが表示される', async () => {
    localStorage.setItem('aorinote_token', 'test-token')
    // ヘッダーとトップページの両方が /api/me を呼ぶ。Response の本文は1回しか読めないので、呼ばれるたびに作る
    vi.spyOn(globalThis, 'fetch').mockImplementation(async () =>
      jsonResponse({ id: 1, nickname: 'じぶん' }),
    )

    renderTop()

    expect(await screen.findByText('ようこそ、じぶん さん')).toBeInTheDocument()
    expect(screen.getByText(NOTICE)).toBeInTheDocument()
  })

  it('未ログインのとき、お試し画面へのリンクが表示される', () => {
    renderTop()

    expect(screen.getByRole('link', { name: 'ログインせずに試す' })).toHaveAttribute(
      'href',
      '/trial',
    )
  })

  it('ログイン済みのとき、お試し画面へのリンクは表示されない', async () => {
    localStorage.setItem('aorinote_token', 'test-token')
    vi.spyOn(globalThis, 'fetch').mockImplementation(async () =>
      jsonResponse({ id: 1, nickname: 'じぶん' }),
    )

    renderTop()

    expect(await screen.findByText('ようこそ、じぶん さん')).toBeInTheDocument()
    expect(screen.queryByRole('link', { name: 'ログインせずに試す' })).not.toBeInTheDocument()
  })
})
