namespace :rabbitmq do
  desc "Create the inbox queue of every existing user (new users get theirs at signup)"
  task declare_inboxes: :environment do
    User.find_each { |user| UserInbox.declare(user.id) }
    puts "Declared #{User.count} inbox queues"
  end
end
