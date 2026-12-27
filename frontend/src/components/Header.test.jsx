import { render, screen } from '@testing-library/react'
import { MemoryRouter } from 'react-router-dom'
import { describe, expect, it, vi } from 'vitest'
import Header from './Header'

function renderHeader() {
  return render(
    <MemoryRouter>
      <Header />
    </MemoryRouter>,
  )
}

describe('Header', () => {
  it('未ログインのとき、お試し・新規登録・ログインへのリンクが表示される', () => {
    renderHeader()

    expect(screen.getByRole('link', { name: 'お試し' })).toHaveAttribute('href', '/trial')
    expect(screen.getByRole('link', { name: '新規登録' })).toHaveAttribute('href', '/signup')
    expect(screen.getByRole('link', { name: 'ログイン' })).toHaveAttribute('href', '/login')
  })

  it('ログイン済みのとき、お試しへのリンクは表示されない', async () => {
    localStorage.setItem('aorinote_token', 'test-token')
    vi.spyOn(globalThis, 'fetch').mockImplementation(
      async () =>
        new Response(JSON.stringify({ id: 1, nickname: 'じぶん' }), {
          status: 200,
          headers: { 'Content-Type': 'application/json' },
        }),
    )

    renderHeader()

    expect(await screen.findByText('じぶんさん')).toBeInTheDocument()
    expect(screen.queryByRole('link', { name: 'お試し' })).not.toBeInTheDocument()
  })

  it('ログイン済みのとき、ニックネームに全体がわかる title が付く', async () => {
    localStorage.setItem('aorinote_token', 'test-token')
    vi.spyOn(globalThis, 'fetch').mockImplementation(
      async () =>
        new Response(
          JSON.stringify({ id: 1, nickname: 'とても長いニックネームのテストユーザー' }),
          {
            status: 200,
            headers: { 'Content-Type': 'application/json' },
          },
        ),
    )

    renderHeader()

    const account = await screen.findByRole('link', {
      name: 'とても長いニックネームのテストユーザーさん',
    })
    expect(account).toHaveAttribute('title', 'とても長いニックネームのテストユーザーさん')
    expect(account).toHaveAttribute('href', '/profile')
  })
})
