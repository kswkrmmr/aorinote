import { useEffect, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import Header from '@/components/Header'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { getToken, clearToken } from '@/lib/auth'
import { useApi, readJson } from '@/lib/api'

function ProfilePage() {
  const navigate = useNavigate()
  const api = useApi()
  const [nickname, setNickname] = useState('')
  const [loginId, setLoginId] = useState('')
  const [initialLoginId, setInitialLoginId] = useState('')
  const [newPassword, setNewPassword] = useState('')
  const [newPasswordConfirmation, setNewPasswordConfirmation] = useState('')
  const [currentPassword, setCurrentPassword] = useState('')
  const [errors, setErrors] = useState([])
  const [saving, setSaving] = useState(false)
  const [saved, setSaved] = useState(false)
  const [withdrawing, setWithdrawing] = useState(false)
  const [withdrawErrors, setWithdrawErrors] = useState([])

  useEffect(() => {
    const token = getToken()
    if (!token) {
      navigate('/login')
      return
    }

    api('/api/me')
      .then((response) => (response ? response.json() : null))
      .then((data) => {
        if (data) {
          setNickname(data.nickname)
          setLoginId(data.login_id)
          setInitialLoginId(data.login_id)
        }
      })
  }, [api, navigate])

  async function handleWithdraw() {
    if (
      !window.confirm(
        '退会すると、このアカウントではログインできなくなります。\n' +
          'あなたが書いたメッセージは、相手の画面には残ります。\n' +
          '本当に退会しますか?',
      )
    ) {
      return
    }

    setWithdrawing(true)
    setWithdrawErrors([])

    try {
      const response = await api('/api/me', { method: 'DELETE' })
      if (!response) return

      if (!response.ok) {
        const data = await readJson(response)
        setWithdrawErrors(data?.errors || [`退会に失敗しました（エラー ${response.status}）`])
        return
      }

      clearToken()
      window.location.href = '/'
    } catch {
      setWithdrawErrors(['通信エラーが発生しました'])
    } finally {
      setWithdrawing(false)
    }
  }

  async function handleSubmit(event) {
    event.preventDefault()
    setErrors([])
    setSaved(false)

    const loginIdChanged = loginId !== initialLoginId
    const passwordChanging = newPassword.length > 0

    if ((loginIdChanged || passwordChanging) && !currentPassword) {
      setErrors(['ログインID・パスワードを変更する場合は現在のパスワードを入力してください'])
      return
    }

    setSaving(true)

    const formData = new FormData()
    formData.append('nickname', nickname)
    if (loginIdChanged) {
      formData.append('login_id', loginId)
    }
    if (passwordChanging) {
      formData.append('password', newPassword)
      formData.append('password_confirmation', newPasswordConfirmation)
    }
    if (loginIdChanged || passwordChanging) {
      formData.append('current_password', currentPassword)
    }

    try {
      const response = await api('/api/me', { method: 'PATCH', body: formData })
      if (!response) return

      const data = await readJson(response)

      if (!response.ok) {
        setErrors(data?.errors || [`更新に失敗しました（エラー ${response.status}）`])
        return
      }

      setNickname(data.nickname)
      setLoginId(data.login_id)
      setInitialLoginId(data.login_id)
      setNewPassword('')
      setNewPasswordConfirmation('')
      setCurrentPassword('')
      setSaved(true)
    } catch {
      setErrors(['通信エラーが発生しました'])
    } finally {
      setSaving(false)
    }
  }

  return (
    <>
      <Header />
      <main className="signup-page">
        <h1>プロフィール編集</h1>
        <form onSubmit={handleSubmit} className="signup-form">
          <div className="form-field">
            <Label htmlFor="nickname">ニックネーム</Label>
            <Input
              id="nickname"
              type="text"
              value={nickname}
              onChange={(event) => setNickname(event.target.value)}
              required
            />
          </div>
          <div className="form-field">
            <Label htmlFor="loginId">ログインID</Label>
            <Input
              id="loginId"
              type="text"
              value={loginId}
              onChange={(event) => setLoginId(event.target.value)}
              autoComplete="username"
              required
            />
            <p className="form-hint">半角英数字と _ で3〜20文字。相手には表示されません</p>
          </div>
          <div className="form-field">
            <Label htmlFor="newPassword">新しいパスワード</Label>
            <Input
              id="newPassword"
              type="password"
              value={newPassword}
              onChange={(event) => setNewPassword(event.target.value)}
              autoComplete="new-password"
            />
            <p className="form-hint">変更しない場合は空欄のままにしてください</p>
          </div>
          {newPassword && (
            <div className="form-field">
              <Label htmlFor="newPasswordConfirmation">新しいパスワード(確認)</Label>
              <Input
                id="newPasswordConfirmation"
                type="password"
                value={newPasswordConfirmation}
                onChange={(event) => setNewPasswordConfirmation(event.target.value)}
                autoComplete="new-password"
              />
            </div>
          )}
          <div className="form-field">
            <Label htmlFor="currentPassword">現在のパスワード</Label>
            <Input
              id="currentPassword"
              type="password"
              value={currentPassword}
              onChange={(event) => setCurrentPassword(event.target.value)}
              autoComplete="current-password"
            />
            <p className="form-hint">ログインID・パスワードを変更する場合のみ必要です</p>
          </div>
          {errors.length > 0 && (
            <ul className="form-errors">
              {errors.map((error) => (
                <li key={error}>{error}</li>
              ))}
            </ul>
          )}
          {saved && <p className="form-hint">更新しました</p>}
          <Button type="submit" disabled={saving}>
            {saving ? '保存中...' : '保存する'}
          </Button>
        </form>

        <section className="withdraw-section">
          <h2>退会</h2>
          <p className="form-hint">
            退会すると、このアカウントではログインできなくなります。
            <br />
            あなたが書いたメッセージは、相手の画面には残ります。
          </p>
          {withdrawErrors.length > 0 && (
            <ul className="form-errors">
              {withdrawErrors.map((error) => (
                <li key={error}>{error}</li>
              ))}
            </ul>
          )}
          <Button variant="outline" onClick={handleWithdraw} disabled={withdrawing}>
            {withdrawing ? '退会処理中...' : '退会する'}
          </Button>
        </section>
      </main>
    </>
  )
}

export default ProfilePage
