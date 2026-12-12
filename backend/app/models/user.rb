class User < ApplicationRecord
  # 退会済みのアカウントはパスワードを持たないため、
  # has_secure_password の必須チェックは使わず、下で条件付きに書く
  has_secure_password validations: false

  has_many :owned_rooms, class_name: "Room", foreign_key: :owner_id, dependent: :destroy, inverse_of: :owner
  has_many :room_members, dependent: :destroy
  has_many :messages, dependent: :destroy

  DELETED_NICKNAME = "退会したユーザー".freeze

  normalizes :email, with: ->(email) { email.strip.downcase }

  scope :active, -> { where(deleted_at: nil) }

  validates :nickname, presence: true
  validates :email, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }, unless: :deleted?
  validates :email, uniqueness: true, allow_nil: true
  validates :password_digest, presence: true, unless: :deleted?
  validates :password, length: { minimum: 8 }, allow_nil: true
  validates :password, confirmation: true

  def deleted?
    deleted_at.present?
  end

  # 退会。メッセージは相手の記録でもあるので消さず、本人の情報だけを消して印を付ける。
  # メールアドレスを空けるのは、同じアドレスで登録し直せるようにするため。
  def withdraw!
    update!(
      deleted_at: Time.current,
      nickname: DELETED_NICKNAME,
      email: nil,
      password_digest: nil
    )
  end

  # パスワードを持たないアカウントは、パスワードでのログインを常に失敗させる
  def authenticate(password)
    return false if password_digest.blank?

    super
  end
end
