require "test_helper"

module Api
  module V1
    class CreatorsControllerTest < ActionDispatch::IntegrationTest
      def json
        JSON.parse(response.body)
      end

      def application_params(overrides = {})
        {
          name: "Jordan Ellis",
          email: "jordan@fieldnotes.fm",
          channel_name: "Field Notes",
          platform: "Podcast",
          audience_size: "25,000",
          genre: "Interview / Long-form",
          pitch: "We talk to people who build things quietly."
        }.merge(overrides)
      end

      test "a completed application creates a creator" do
        assert_difference("Creator.count", 1) do
          post api_v1_creators_url, params: { creator: application_params }, as: :json
        end

        assert_response :created
        assert_equal "Field Notes", json["channel_name"]
        assert_equal "Interview / Long-form", json["genre"]
        assert_not_nil json["id"]

        creator = Creator.find(json["id"])
        assert_equal "25,000", creator.audience_size
        assert_equal "We talk to people who build things quietly.", creator.pitch
      end

      test "an application needs no password" do
        post api_v1_creators_url, params: { creator: application_params }, as: :json

        assert_response :created
        assert_nil Creator.find(json["id"]).password_digest
      end

      test "the optional fields may be left blank" do
        assert_difference("Creator.count", 1) do
          post api_v1_creators_url,
               params: { creator: { name: "Jordan Ellis", email: "jordan@fieldnotes.fm" } },
               as: :json
        end

        assert_response :created
      end

      test "a missing name is rejected with a readable message" do
        assert_no_difference("Creator.count") do
          post api_v1_creators_url, params: { creator: application_params(name: "") }, as: :json
        end

        assert_response :unprocessable_content
        assert_includes json["messages"], "Name can't be blank"
      end

      test "a half-typed email is rejected" do
        assert_no_difference("Creator.count") do
          post api_v1_creators_url, params: { creator: application_params(email: "jordan@") }, as: :json
        end

        assert_response :unprocessable_content
        assert_includes json["messages"], "Email must be a full email address"
      end

      test "applying twice with one email says so" do
        post api_v1_creators_url, params: { creator: application_params }, as: :json
        assert_response :created

        assert_no_difference("Creator.count") do
          post api_v1_creators_url, params: { creator: application_params(email: "JORDAN@fieldnotes.fm") }, as: :json
        end

        assert_response :unprocessable_content
        assert_includes json["messages"], "Email has already applied"
      end

      test "the email is stored normalized" do
        post api_v1_creators_url, params: { creator: application_params(email: "  Jordan@FieldNotes.fm ") }, as: :json

        assert_response :created
        assert_equal "jordan@fieldnotes.fm", json["email"]
      end

      # Counts the limiter's increments, since the test cache stores nothing.
      def with_counted_rate_limit
        store = CreatorsController.cache_store
        counts = Hash.new(0)
        store.define_singleton_method(:increment) { |key, *, **| counts[key] += 1 }
        yield
      ensure
        store.singleton_class.remove_method(:increment)
      end

      test "a flood of applications is turned away" do
        with_counted_rate_limit do
          600.times { post api_v1_creators_url, params: { creator: { name: "" } }, as: :json }
          assert_response :unprocessable_content

          assert_no_difference("Creator.count") do
            post api_v1_creators_url, params: { creator: application_params }, as: :json
          end
          assert_response :too_many_requests
          assert_equal 1, json["messages"].size
        end
      end

      # The bucket is shared by the whole site, so the visitors who mistype an
      # email must not spend the budget everyone else is applying on.
      test "a run of rejected applications leaves room for a good one" do
        with_counted_rate_limit do
          60.times { post api_v1_creators_url, params: { creator: { name: "" } }, as: :json }
          assert_response :unprocessable_content

          assert_difference("Creator.count", 1) do
            post api_v1_creators_url, params: { creator: application_params }, as: :json
          end
          assert_response :created
        end
      end
    end
  end
end
