require 'rails_helper'

RSpec.describe "Google sign-in", type: :request do
  before { OmniAuth.config.test_mode = true }

  after do
    OmniAuth.config.mock_auth.delete(:google_oauth2)
    OmniAuth.config.test_mode = false
  end

  def sign_in_as(email)
    OmniAuth.config.mock_auth[:google_oauth2] =
      OmniAuth::AuthHash.new(provider: "google_oauth2", uid: "1", info: { email: email })
    post user_google_oauth2_omniauth_authorize_path
    follow_redirect!
  end

  it "signs in a configured user and records who they are for live connections" do
    user = FactoryBot.create(:student)
    sign_in_as(user.email)
    expect(flash[:notice]).to include("Google")
    expect(session[:user_id]).to eq(user.id)
    get courses_path
    expect(response).to have_http_status(:success)
    expect(response.body).to include(user.email)
  end

  it "refuses an unknown address without creating an account" do
    expect { sign_in_as("stranger@example.com") }.not_to change(User, :count)
    expect(response).to redirect_to(new_user_session_path)
    expect(flash[:warning]).to include("stranger@example.com")
    expect(session[:user_id]).to be_nil
    get courses_path
    expect(response).to redirect_to(new_user_session_path)
  end
end
