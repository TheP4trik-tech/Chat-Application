require "rails_helper"

RSpec.describe "Web chats", type: :request do
  let(:ann) { create(:user, first_name: "Ann") }
  let(:bob) { create(:user, first_name: "Bob") }
  let(:eve) { create(:user, first_name: "Eve") }
  let!(:chat) { create(:chat, sender: ann, recipient: bob) }

  describe "GET /chats" do
    it "lists only your chats with the last message" do
      create(:chat, sender: bob, recipient: eve)
      create(:message, chat: chat, sender: bob, content: "See you tomorrow")
      web_login(ann)

      get "/chats"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("See you tomorrow", %(href="/chats/#{chat.id}"))
      expect(response.body).not_to include("Eve")
    end
  end

  describe "GET /chats/:id" do
    it "shows the chat to a participant" do
      create(:message, chat: chat, sender: bob, content: "Private hello")
      web_login(ann)

      get "/chats/#{chat.id}"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Private hello")
    end

    it "answers 404 to someone who isn't in the chat" do
      create(:message, chat: chat, sender: bob, content: "Private hello")
      web_login(eve)

      get "/chats/#{chat.id}"
      expect(response).to have_http_status(:not_found)
      expect(response.body).not_to include("Private hello")
    end
  end

  describe "POST /chats/:chat_id/messages" do
    it "lets a participant send a message" do
      web_login(ann)

      expect { post "/chats/#{chat.id}/messages", params: { message: { content: "Hi Bob" } } }
        .to change { chat.messages.count }.by(1)
      expect(response).to redirect_to("/chats/#{chat.id}")
    end

    it "answers 404 to someone who isn't in the chat and saves nothing" do
      web_login(eve)

      expect { post "/chats/#{chat.id}/messages", params: { message: { content: "intruder" } } }
        .not_to change(Message, :count)
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "POST /chats" do
    it "opens the existing chat instead of creating a second one (either direction)" do
      web_login(bob)

      expect { post "/chats", params: { recipient_id: ann.id } }.not_to change(Chat, :count)
      expect(response).to redirect_to("/chats/#{chat.id}")
    end

    it "creates a new chat with someone you haven't talked to" do
      web_login(ann)

      expect { post "/chats", params: { recipient_id: eve.id } }.to change(Chat, :count).by(1)
      expect(response).to redirect_to("/chats/#{Chat.last.id}")
    end

    it "refuses a chat with yourself" do
      web_login(ann)

      expect { post "/chats", params: { recipient_id: ann.id } }.not_to change(Chat, :count)
      expect(response).to redirect_to("/people")
    end
  end

  describe "GET /people" do
    it "lists everyone else with Open chat / Start chat" do
      eve # create
      web_login(ann)

      get "/people"
      expect(response.body).to include(%(href="/chats/#{chat.id}">Open chat))
      expect(response.body).to include(%(name="recipient_id" value="#{eve.id}"))
      expect(response.body).not_to include(%(name="recipient_id" value="#{ann.id}"))
    end
  end
end
