require "io/console"

namespace :admins do
  desc "Create an admin, or reset an existing admin's password. Leave the password blank for Google sign-in only. Usage: bin/rails admins:save EMAIL=a@b.com NAME='Ana'"
  task save: :environment do
    email = ENV["EMAIL"].presence || abort("Set EMAIL.")
    admin = Admin.find_or_initialize_by(email: email)
    admin.name = ENV["NAME"] if ENV["NAME"].present?
    # Typed at a prompt rather than passed as an argument, which would leave it
    # in the shell history.
    password = $stdin.tty? ? $stdin.getpass("Password (12 characters or more, or blank for Google sign-in only): ") : $stdin.gets.to_s.chomp
    # Blank: a new admin gets a password nobody knows, and an existing one keeps theirs.
    password = SecureRandom.base58(40) if password.empty? && admin.new_record?
    admin.password = password if password.present?

    created = admin.new_record?
    abort admin.errors.full_messages.to_sentence unless admin.save
    puts created ? "Created admin #{admin.email}." : "Updated #{admin.email}.#{" They're signed out everywhere." if password.present?}"
  end

  desc "Remove an admin, which signs them out everywhere. Usage: bin/rails admins:remove EMAIL=a@b.com"
  task remove: :environment do
    admin = Admin.find_by(email: ENV["EMAIL"].presence || abort("Set EMAIL.")) || abort("No admin has that email.")
    admin.destroy!
    puts "Removed #{admin.email}."
  end
end
