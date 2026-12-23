require "test_helper"

class AdminSessionTest < ActiveSupport::TestCase
  test "stores a digest, never the token" do
    session = AdminSession.start!(admins(:dana))

    assert_not_includes session.reload.attributes.values, session.token
    assert_nil AdminSession.find(session.id).token
  end

  test "stops working when it expires, and the next sign in clears it" do
    old = AdminSession.start!(admins(:dana))
    assert_equal old, AdminSession.find_live(old.token)

    travel AdminSession::LIFETIME + 1.second do
      assert_nil AdminSession.find_live(old.token)
      AdminSession.start!(admins(:dana))
      assert_not AdminSession.exists?(old.id)
    end
  end
end
