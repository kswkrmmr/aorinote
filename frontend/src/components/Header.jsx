import { useEffect, useState } from 'react'
import { Link } from 'react-router-dom'
import { Button, buttonVariants } from '@/components/ui/button'
import { getToken, clearToken } from '@/lib/auth'
import { apiFetch } from '@/lib/api'
import { cn } from '@/lib/utils'

const headerOutlineButton = cn(
  buttonVariants({ variant: 'outline' }),
  'border-[var(--brand)] text-[var(--brand)] hover:bg-[var(--brand-bg)]',
)

// お試しは登録・ログインより控えめに見せる（枠なし）
const headerGhostButton = cn(
  buttonVariants({ variant: 'ghost' }),
  'text-[var(--brand)] hover:bg-[var(--brand-bg)] hover:text-[var(--brand)]',
)

function Header() {
  const loggedIn = Boolean(getToken())
  const [nickname, setNickname] = useState('')

  useEffect(() => {
    if (!loggedIn) {
      return
    }

    // ヘッダーは全画面に出るため、401でもログイン画面へは飛ばさず表示を諦めるだけにする
    apiFetch('/api/me')
      .then((response) => (response.ok ? response.json() : null))
      .then((data) => {
        if (data) {
          setNickname(data.nickname)
        }
      })
  }, [loggedIn])

  async function handleLogout() {
    try {
      await apiFetch('/api/logout', { method: 'DELETE' })
    } finally {
      clearToken()
      window.location.href = '/'
    }
  }

  return (
    <header className="app-header">
      <Link to="/" className="app-header-logo">
        あおりのて
      </Link>
      <nav className={loggedIn ? 'app-header-nav app-header-nav-member' : 'app-header-nav'}>
        {loggedIn ? (
          <>
            {nickname && (
              // 長いニックネームは画面では「…」で省略するので、全体を title で見られるようにする
              <Link to="/profile" className="app-header-account" title={`${nickname}さん`}>
                {nickname}さん
              </Link>
            )}
            <Link to="/rooms" className={headerOutlineButton}>
              ルーム一覧
            </Link>
            <Button onClick={handleLogout}>ログアウト</Button>
          </>
        ) : (
          <>
            <Link to="/trial" className={headerGhostButton}>
              お試し
            </Link>
            <Link to="/signup" className={buttonVariants()}>
              新規登録
            </Link>
            <Link to="/login" className={headerOutlineButton}>
              ログイン
            </Link>
          </>
        )}
      </nav>
    </header>
  )
}

export default Header
