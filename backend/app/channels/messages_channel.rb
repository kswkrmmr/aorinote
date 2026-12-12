class MessagesChannel < ApplicationCable::Channel
  def subscribed
    room = Room.joins(:room_members)
      .where(room_members: { user_id: current_user.id })
      .find_by(id: params[:room_id])

    if room
      stream_for room
    else
      reject
    end
  end
end
