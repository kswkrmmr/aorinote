import { describe, expect, it } from 'vitest'
import { buildInvitationMessage } from './invitation'

describe('buildInvitationMessage', () => {
  it('アプリ名と招待URLを含む', () => {
    const message = buildInvitationMessage('https://example.com/invitations/abc')

    expect(message).toContain('あおりのて')
    expect(message).toContain('https://example.com/invitations/abc')
  })
})
