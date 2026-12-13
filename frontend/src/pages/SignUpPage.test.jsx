import { render, screen } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { MemoryRouter, Route, Routes } from 'react-router-dom'
import { describe, expect, it, vi } from 'vitest'
import SignUpPage from './SignUpPage'

function jsonResponse(body, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json' },
  })
}

function renderSignUp() {
  return render(
    <MemoryRouter initialEntries={['/signup']}>
      <Routes>
        <Route path="/signup" element={<SignUpPage />} />
        <Route path="/rooms" element={<p>ルーム一覧の画面</p>} />
      </Routes>
    </MemoryRouter>,
  )
}

describe('SignUpPage', () => {
  it('入力したログインIDが POST /api/users に送られる', async () => {
    const user = userEvent.setup()
    const fetchMock = vi
      .spyOn(globalThis, 'fetch')
      .mockImplementation(async () =>
        jsonResponse(
          { token: 'new-token', user: { id: 1, nickname: 'たろう', login_id: 'taro_01' } },
          201,
        ),
      )

    renderSignUp()

    await user.type(screen.getByLabelText('ニックネーム'), 'たろう')
    await user.type(screen.getByLabelText('ログインID'), 'taro_01')
    await user.type(screen.getByLabelText('パスワード'), 'password123')
    await user.type(screen.getByLabelText('パスワード(確認)'), 'password123')
    await user.click(screen.getByRole('button', { name: '登録する' }))

    expect(await screen.findByText('ルーム一覧の画面')).toBeInTheDocument()
    const [url, options] = fetchMock.mock.calls.find(([calledUrl]) =>
      calledUrl.endsWith('/api/users'),
    )
    expect(url).toMatch(/\/api\/users$/)
    expect(JSON.parse(options.body)).toEqual({
      user: {
        nickname: 'たろう',
        login_id: 'taro_01',
        password: 'password123',
        password_confirmation: 'password123',
      },
    })
    expect(localStorage.getItem('aorinote_token')).toBe('new-token')
  })

  it('ログインIDの決まりと、相手には表示されないことを案内する', () => {
    renderSignUp()

    expect(
      screen.getByText('半角英数字と _ で3〜20文字。相手には表示されません'),
    ).toBeInTheDocument()
  })
})
