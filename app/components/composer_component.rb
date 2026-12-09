# Conversation.jsx MessageComposer: character meter, rounded text box, round gradient send
# button. A normal form: with Turbo it answers with a Turbo Stream (no page reload), without
# JavaScript it still posts and redirects. composer_controller.js does Enter-to-send, the
# meter and clearing the box after a successful send.
class ComposerComponent < ViewComponent::Base
  def initialize(form_url:, placeholder:)
    @form_url = form_url
    @placeholder = placeholder
  end

  # Read from the model's validation, so the limit lives in one place (React mirrors it in MAX_LENGTH)
  def max_length
    Message.validators_on(:content).grep(ActiveModel::Validations::LengthValidator).first.options[:maximum]
  end
end
