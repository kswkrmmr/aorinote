require "rails_helper"

RSpec.describe MessagesChannel, type: :channel do
  let(:user) { create(:user) }
  let(:room) { create(:room, owner: user) }

  before do
    stub_connection(current_user: user)
  end

  it "subscribes and streams for the room when the user is a room member" do
    create(:room_member, room: room, user: user, partner_display_name: "妻")

    subscribe(room_id: room.id)

    expect(subscription).to be_confirmed
    expect(subscription).to have_stream_for(room)
  end

  it "rejects the subscription for a room the user is not a member of" do
    other_room = create(:room)

    subscribe(room_id: other_room.id)

    expect(subscription).to be_rejected
  end
end
