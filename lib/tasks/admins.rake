require "io/console"

namespace :admins do
  desc "Create an admin, or reset an existing admin's password. Usage: bin/rails admins:save EMAIL=a@b.com NAME='Ana'"
  task save: :environment do
    email = ENV["EMAIL"].presence || abort("Set EMAIL.")
    admin = Admin.find_or_initialize_by(email: email)
    admin.name = ENV["NAME"] if ENV["NAME"].present?
    # Typed at a prompt rather than passed as an argument, which would leave it
    # in the shell history.
    admin.password = $stdin.tty? ? $stdin.getpass("Password (12 characters or more): ") : $stdin.gets.to_s.chomp

    created = admin.new_record?
    abort admin.errors.full_messages.to_sentence unless admin.save
    puts created ? "Created admin #{admin.email}." : "Updated #{admin.email} and signed them out everywhere."
  end
end
