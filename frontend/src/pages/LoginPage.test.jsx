import { render, screen } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { MemoryRouter, Route, Routes } from 'react-router-dom'
import { describe, expect, it, vi } from 'vitest'
import LoginPage from './LoginPage'

function jsonResponse(body, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json' },
  })
}

function renderLogin() {
  return render(
    <MemoryRouter initialEntries={['/login']}>
      <Routes>
        <Route path="/login" element={<LoginPage />} />
        <Route path="/rooms" element={<p>ルーム一覧の画面</p>} />
      </Routes>
    </MemoryRouter>,
  )
}

describe('LoginPage', () => {
  it('入力したログインIDが POST /api/login に送られる', async () => {
    const user = userEvent.setup()
    const fetchMock = vi.spyOn(globalThis, 'fetch').mockImplementation(async () =>
      jsonResponse({
        token: 'login-token',
        user: { id: 1, nickname: 'たろう', login_id: 'taro_01' },
      }),
    )

    renderLogin()

    await user.type(screen.getByLabelText('ログインID'), 'taro_01')
    await user.type(screen.getByLabelText('パスワード'), 'password123')
    await user.click(screen.getByRole('button', { name: 'ログイン' }))

    expect(await screen.findByText('ルーム一覧の画面')).toBeInTheDocument()
    const [, options] = fetchMock.mock.calls.find(([calledUrl]) => calledUrl.endsWith('/api/login'))
    expect(JSON.parse(options.body)).toEqual({ login_id: 'taro_01', password: 'password123' })
    expect(localStorage.getItem('aorinote_token')).toBe('login-token')
  })

  it('ログインに失敗したらエラーを表示する', async () => {
    const user = userEvent.setup()
    vi.spyOn(globalThis, 'fetch').mockImplementation(async () =>
      jsonResponse({ errors: ['ログインIDまたはパスワードが正しくありません'] }, 401),
    )

    renderLogin()

    await user.type(screen.getByLabelText('ログインID'), 'taro_01')
    await user.type(screen.getByLabelText('パスワード'), 'wrongpassword')
    await user.click(screen.getByRole('button', { name: 'ログイン' }))

    expect(
      await screen.findByText('ログインIDまたはパスワードが正しくありません'),
    ).toBeInTheDocument()
    expect(localStorage.getItem('aorinote_token')).toBeNull()
  })
})
