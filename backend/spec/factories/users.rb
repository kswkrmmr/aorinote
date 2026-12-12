FactoryBot.define do
  factory :user do
    nickname { Faker::Internet.unique.username(specifier: 5..10) }
    sequence(:login_id) { |n| "user_#{n}" }
    password { "password123" }
  end
end
