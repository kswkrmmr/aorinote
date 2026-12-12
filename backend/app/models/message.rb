class Message < ApplicationRecord
  belongs_to :room
  belongs_to :user

  validates :original_body, presence: true
  validates :translated_body, presence: true
end
