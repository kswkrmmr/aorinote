FactoryBot.define do
  factory :message do
    room
    user
    original_body { "洗い物しておいて" }
    translated_body { "え、洗い物まだなの？ もしかしてお皿が自分で洗われるの待ってる感じ？" }
  end
end
