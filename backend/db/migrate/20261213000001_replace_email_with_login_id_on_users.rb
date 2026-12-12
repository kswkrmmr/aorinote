# 個人情報を持たないため、メールアドレスをやめてログインIDにする
class ReplaceEmailWithLoginIdOnUsers < ActiveRecord::Migration[8.1]
  def up
    add_column :users, :login_id, :string
    # 本番データはまだないが、開発用の DB の既存ユーザーが migrate で失敗しないよう仮の ID を入れる。
    # 退会済みのユーザーは null のまま（同じ ID で登録し直せるようにするため）
    execute "UPDATE users SET login_id = 'user' || id WHERE deleted_at IS NULL"
    # PostgreSQL のユニーク制約は null 同士を重複とみなさないので、退会済み（null）は何件あってもよい
    add_index :users, :login_id, unique: true

    remove_index :users, :email
    remove_column :users, :email
  end

  def down
    add_column :users, :email, :string
    add_index :users, :email, unique: true

    remove_index :users, :login_id
    remove_column :users, :login_id
  end
end
