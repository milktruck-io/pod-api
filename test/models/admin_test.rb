require "test_helper"

class AdminTest < ActiveSupport::TestCase
  test "email is unique whatever its case or spacing" do
    copy = Admin.new(name: "Copy", email: "  DANA@example.com ", password: "a long enough one")

    assert_not copy.valid?
    assert_includes copy.errors[:email], "has already been taken"
  end

  test "rejects a short password" do
    admin = Admin.new(name: "New", email: "new@example.com", password: "elevenchars")

    assert_not admin.valid?
    assert admin.errors[:password].any?
  end

  test "changing the password ends that admin's sessions only" do
    dana = AdminSession.start!(admins(:dana))
    marcus = AdminSession.start!(admins(:marcus))

    admins(:dana).update!(password: "a brand new password")

    assert_nil AdminSession.find_live(dana.token)
    assert_equal marcus, AdminSession.find_live(marcus.token)
  end

  test "changing the name keeps sessions" do
    session = AdminSession.start!(admins(:dana))
    admins(:dana).update!(name: "Dana O.")
    assert_equal session, AdminSession.find_live(session.token)
  end
end
