require "rails_helper"

RSpec.describe User, type: :model do
  describe "validations" do
    it "is valid with a valid login_id and password" do
      user = build(:user)
      expect(user).to be_valid
    end

    it "is invalid without a nickname" do
      user = build(:user, nickname: nil)
      expect(user).not_to be_valid
      expect(user.errors[:nickname]).to include("を入力してください")
    end

    it "is valid after withdrawal, when it has neither login_id nor password" do
      user = create(:user)
      user.withdraw!

      expect(user).to be_valid
    end

    it "ログインIDがなければ無効" do
      user = build(:user, login_id: nil)

      expect(user).not_to be_valid
      expect(user.errors.full_messages).to include("ログインIDを入力してください")
    end

    it "ログインIDが3文字未満なら無効" do
      expect(build(:user, login_id: "ab")).not_to be_valid
    end

    it "ログインIDが3文字・20文字なら有効" do
      expect(build(:user, login_id: "abc")).to be_valid
      expect(build(:user, login_id: "a" * 20)).to be_valid
    end

    it "ログインIDが20文字を超えると無効" do
      expect(build(:user, login_id: "a" * 21)).not_to be_valid
    end

    it "ログインIDに半角英数字と _ 以外を使うと無効" do
      [ "taro-01", "taro.01", "taro 01", "たろう01", "taro@x" ].each do |login_id|
        user = build(:user, login_id: login_id)

        expect(user).not_to be_valid, "#{login_id} は無効のはず"
        expect(user.errors[:login_id]).to include("は半角英数字と _ で3〜20文字にしてください")
      end
    end

    it "同じログインIDは使えない" do
      create(:user, login_id: "taro_01")
      user = build(:user, login_id: "taro_01")

      expect(user).not_to be_valid
      expect(user.errors[:login_id]).to include("はすでに存在します")
    end

    it "大文字小文字が違うだけのログインIDも重複とみなす" do
      create(:user, login_id: "taro_01")

      expect(build(:user, login_id: "TARO_01")).not_to be_valid
    end

    it "is invalid with a password shorter than 8 characters" do
      user = build(:user, password: "short1")

      expect(user).not_to be_valid
      expect(user.errors[:password]).to include("は8文字以上で入力してください")
    end

    it "is valid without a password when the password is not being changed" do
      user = create(:user)
      reloaded_user = User.find(user.id)
      reloaded_user.login_id = "changed_id"

      expect(reloaded_user).to be_valid
    end
  end

  describe "ログインIDの正規化" do
    it "前後の空白を除き、小文字にそろえて保存する" do
      user = create(:user, login_id: "  Taro_01  ")

      expect(user.login_id).to eq("taro_01")
    end
  end

  describe "#authenticate" do
    it "returns the user when the password is correct" do
      user = create(:user, password: "password123")

      expect(user.authenticate("password123")).to eq(user)
    end

    it "returns false when the password is incorrect" do
      user = create(:user, password: "password123")

      expect(user.authenticate("wrongpassword")).to eq(false)
    end
  end

  describe "#withdraw!" do
    let(:partner) { create(:user) }
    let(:user) { create(:user) }

    it "keeps the conversation but clears the personal information" do
      room = create(:room, owner: user)
      create(:room_member, room: room, user: user, partner_display_name: "あいて")
      create(:room_member, room: room, user: partner, partner_display_name: "本人")
      message = create(:message, room: room, user: user, translated_body: "残るはず")

      user.withdraw!

      expect(Room.exists?(room.id)).to be(true)
      expect(Message.find(message.id).translated_body).to eq("残るはず")
      expect(room.room_members.count).to eq(2)
    end

    it "ログインIDを空にし、同じIDで登録し直せるようにする" do
      user.update!(login_id: "again_id")

      user.withdraw!

      expect(user.reload.login_id).to be_nil
      expect(build(:user, login_id: "again_id")).to be_valid
    end

    it "removes the password and renames the account" do
      user.withdraw!
      user.reload

      expect(user.password_digest).to be_nil
      expect(user.nickname).to eq("退会したユーザー")
      expect(user).to be_deleted
    end

    it "is excluded from the active scope" do
      user.withdraw!

      expect(User.active).not_to include(user)
    end
  end
end
