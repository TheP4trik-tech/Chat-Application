require "rails_helper"

RSpec.describe "Web signup", type: :request do
  let(:valid_params) do
    { user: { first_name: "Eva", last_name: "Nová", email: "eva@example.com",
              password: "password123", password_confirmation: "password123" } }
  end

  it "creates the account, logs in and lands in the main room" do
    expect { post "/signup", params: valid_params }.to change(User, :count).by(1)
    expect(response).to redirect_to("/room")

    get "/room"
    expect(response).to have_http_status(:ok)
  end

  it "creates the user's RabbitMQ inbox like the API signup" do
    post "/signup", params: valid_params
    expect(UserInbox).to have_received(:declare).with(User.find_by!(email: "eva@example.com").id)
  end

  it "shows errors and creates nothing when fields are missing" do
    params = valid_params.deep_merge(user: { first_name: "", password_confirmation: "different" })
    expect { post "/signup", params: params }.not_to change(User, :count)
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("First name can&#39;t be blank")
    expect(response.body).to include("Password confirmation doesn&#39;t match")
  end
end
