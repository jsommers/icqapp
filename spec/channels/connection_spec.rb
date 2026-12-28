require 'rails_helper'

RSpec.describe ApplicationCable::Connection, type: :channel do
  it "identifies the signed-in user" do
    user = FactoryBot.create(:student)
    cookies.encrypted["_icqapp2_session"] = { value: { "user_id" => user.id } }
    connect "/cable"
    expect(connection.current_user).to eq(user)
  end

  it "rejects a session with no user, or one that no longer exists" do
    [nil, 0].each do |id|
      cookies.encrypted["_icqapp2_session"] = { value: { "user_id" => id } }
      expect { connect "/cable" }.to have_rejected_connection
    end
  end

  it "rejects a visitor with no session at all" do
    expect { connect "/cable" }.to have_rejected_connection
  end
end
