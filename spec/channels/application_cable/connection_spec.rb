require "rails_helper"

RSpec.describe ApplicationCable::Connection, type: :channel do
  let(:user) { create(:user) }

  # The frontend sends the JWT as an extra WebSocket subprotocol next to Action Cable's own one.
  def connect_with_protocols(*protocols)
    connect "/cable", headers: { "Sec-WebSocket-Protocol" => protocols.join(", ") }
  end

  def token_for(user)
    Warden::JWTAuth::UserEncoder.new.call(user, :user, nil).first
  end

  it "connects with a valid JWT and identifies the user" do
    connect_with_protocols("actioncable-v1-json", token_for(user))

    expect(connection.current_user).to eq(user)
  end

  it "finds the token regardless of its position among the subprotocols" do
    connect_with_protocols(token_for(user), "actioncable-v1-json", "actioncable-unsupported")

    expect(connection.current_user).to eq(user)
  end

  it "rejects a connection without a token" do
    expect { connect_with_protocols("actioncable-v1-json") }.to have_rejected_connection
  end

  it "rejects a connection with no subprotocol header at all" do
    expect { connect "/cable" }.to have_rejected_connection
  end

  it "rejects a malformed token" do
    expect { connect_with_protocols("actioncable-v1-json", "not-a-jwt") }.to have_rejected_connection
  end

  it "rejects a token signed with a different secret" do
    user.reload # jti is assigned on create
    forged = JWT.encode({ sub: user.id.to_s, scp: "user", jti: user.jti, exp: 1.hour.from_now.to_i },
                        "not-the-real-secret", "HS256")

    expect { connect_with_protocols("actioncable-v1-json", forged) }.to have_rejected_connection
  end

  it "rejects a revoked token (after logout / password change)" do
    token = token_for(user)
    User.revoke_jwt(nil, user)

    expect { connect_with_protocols("actioncable-v1-json", token) }.to have_rejected_connection
  end

  it "rejects an expired token" do
    token = token_for(user)

    travel 121.minutes do
      expect { connect_with_protocols("actioncable-v1-json", token) }.to have_rejected_connection
    end
  end

  it "rejects a token for a user that no longer exists" do
    token = token_for(user)
    user.destroy!

    expect { connect_with_protocols("actioncable-v1-json", token) }.to have_rejected_connection
  end
end
