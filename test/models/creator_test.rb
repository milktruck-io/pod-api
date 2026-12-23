require "test_helper"

class CreatorTest < ActiveSupport::TestCase
  test "an application saves without a password" do
    creator = Creator.new(name: "Jordan Ellis", email: "jordan@fieldnotes.fm")

    assert creator.save
    assert_nil creator.password_digest
  end

  test "a creator still authenticates once a password is set" do
    creator = Creator.create!(name: "Jordan Ellis", email: "jordan@fieldnotes.fm", password: "podcollective")

    assert creator.authenticate("podcollective")
    assert_not creator.authenticate("wrong")
  end

  test "name and a full email are required" do
    assert_not Creator.new(email: "jordan@fieldnotes.fm").valid?
    assert_not Creator.new(name: "Jordan Ellis").valid?
    assert_not Creator.new(name: "Jordan Ellis", email: "jordan@").valid?
  end

  test "email is normalized before it is checked for uniqueness" do
    Creator.create!(name: "Jordan Ellis", email: "jordan@fieldnotes.fm")
    duplicate = Creator.new(name: "Jordan Ellis", email: " JORDAN@fieldnotes.fm ")

    assert_not duplicate.valid?
    assert_includes duplicate.errors.full_messages, "Email has already applied"
  end
end
