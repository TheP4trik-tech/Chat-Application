require "rails_helper"

RSpec.describe "Web root (GET /)", type: :request do
  let(:iphone) { "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 Mobile/15E148" }
  let(:android) { "Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 Chrome/120.0 Mobile Safari/537.36" }
  let(:mac) { "Mozilla/5.0 (Macintosh; Intel Mac OS X 14_0) AppleWebKit/537.36 Chrome/120.0 Safari/537.36" }

  it "sends phones to the React app" do
    [ iphone, android ].each do |agent|
      get "/", headers: { "User-Agent" => agent }
      expect(response).to redirect_to(Rails.configuration.x.react_app_url)
    end
  end

  it "sends a logged-out desktop to the ERB login" do
    get "/", headers: { "User-Agent" => mac }
    expect(response).to redirect_to("/login")
  end

  it "sends a logged-in desktop to the main room" do
    web_login(create(:user))
    get "/", headers: { "User-Agent" => mac }
    expect(response).to redirect_to("/room")
  end
end
