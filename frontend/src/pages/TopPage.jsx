import { useEffect, useState } from 'react'
import { Link } from 'react-router-dom'
import '../App.css'
import Header from '@/components/Header'
import { buttonVariants } from '@/components/ui/button'
import { getToken, clearToken } from '@/lib/auth'
import { apiFetch } from '@/lib/api'

function TopPage() {
  const [currentUser, setCurrentUser] = useState(null)
  const [checkingSession, setCheckingSession] = useState(true)

  useEffect(() => {
    const token = getToken()
    if (!token) {
      setCheckingSession(false)
      return
    }

    // トップは未ログインでも見える画面なので、401でもログイン画面へは飛ばさない
    apiFetch('/api/me')
      .then((response) => (response.ok ? response.json() : null))
      .then((data) => {
        if (data) {
          setCurrentUser(data)
        } else {
          clearToken()
        }
      })
      .finally(() => setCheckingSession(false))
  }, [])

  return (
    <>
      <Header />
      <main className="top-page">
        {/* SNS で共有したときと同じ画像（public/ogp.jpg）を、トップの絵として使う */}
        <img src="/ogp.jpg" alt="あおりのて" className="top-image" width="1200" height="630" />
        <p className="catchphrase">その一言、AIがいい感じに煽ってお届けします。</p>
        <p className="description">
          あおりのては、あなたの言葉をAIがちょっとイラッとする煽り口調に変えて、仲の良い相手に届けるチャットアプリです。
        </p>
        <p className="form-hint">
          仲の良い相手と、ネタとして楽しんでください。本気のケンカには使わないでね。
        </p>

        {checkingSession ? null : currentUser ? (
          <div className="session-status">
            <p>ようこそ、{currentUser.nickname} さん</p>
            <Link to="/rooms/new" className={buttonVariants()}>
              ルームを作成する
            </Link>
          </div>
        ) : (
          <div className="top-page-cta">
            <Link to="/signup" className={buttonVariants()}>
              はじめてみる
            </Link>
            <Link to="/trial" className={buttonVariants({ variant: 'outline' })}>
              ログインせずに試す
            </Link>
            <p className="form-hint">
              すでにアカウントをお持ちの方は
              <Link to="/login" className="text-link">
                ログイン
              </Link>
            </p>
          </div>
        )}
      </main>
    </>
  )
}

export default TopPage
