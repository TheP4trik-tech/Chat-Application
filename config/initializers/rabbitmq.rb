require "dotenv"
RABBITMQ_CONNECTION = Bunny.new(ENV["BROKER_URL"])
# Specs stub RabbitmqPublisher and UserInbox globally (spec/rails_helper.rb), so the test env
# never needs a broker. Connecting here would crash every Rails command in CI,
# where BROKER_URL isn't set and Bunny falls back to 127.0.0.1:5672.
RABBITMQ_CONNECTION.start unless Rails.env.test?
