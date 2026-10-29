require "test_helper"

module Api
  module V1
    class UploadsControllerTest < ActionDispatch::IntegrationTest
      def png(filename: "cover.png", type: "image/png")
        fixture_file_upload("#{filename}", type)
      end

      def json
        JSON.parse(response.body)
      end

      test "stores an image and returns a usable URL" do
        assert_difference("ActiveStorage::Blob.count", 1) do
          post api_v1_uploads_url, params: { file: png }
        end

        assert_response :created
        assert_equal "cover.png", json["filename"]
        assert_equal "image/png", json["content_type"]
        assert json["web_renderable"]
        assert json["byte_size"].positive?
        assert_includes json["url"], "/rails/active_storage/blobs/"
      end

      test "the returned URL is absolute, so a cross-origin frontend can use it" do
        post api_v1_uploads_url, params: { file: png }
        assert_match %r{\Ahttps?://}, json["url"]
      end

      test "the stored bytes match what was uploaded" do
        post api_v1_uploads_url, params: { file: png }
        blob = ActiveStorage::Blob.last
        assert_equal Rails.root.join("test/fixtures/files/cover.png").binread, blob.download
      end

      test "rejects a non-image" do
        assert_no_difference("ActiveStorage::Blob.count") do
          post api_v1_uploads_url, params: { file: fixture_file_upload("notes.txt", "text/plain") }
        end

        assert_response :unprocessable_content
        assert_equal "invalid", json["error"]
        assert_match(/isn't an image/, json["messages"].first)
      end

      test "rejects a file over the size limit" do
        oversized = Tempfile.new([ "big", ".png" ], binmode: true)
        oversized.write("0" * (UploadsController::MAX_BYTES + 1))
        oversized.rewind

        assert_no_difference("ActiveStorage::Blob.count") do
          post api_v1_uploads_url, params: { file: Rack::Test::UploadedFile.new(oversized.path, "image/png") }
        end

        assert_response :unprocessable_content
        assert_match(/larger than 10 MB/, json["messages"].first)
      ensure
        oversized&.close!
      end

      test "rejects a request with no file" do
        assert_no_difference("ActiveStorage::Blob.count") do
          post api_v1_uploads_url
        end

        assert_response :unprocessable_content
        assert_match(/No file was sent/, json["messages"].first)
      end

      test "infers HEIC from the extension and flags it as not web renderable" do
        post api_v1_uploads_url, params: { file: png(filename: "cover.png", type: "application/octet-stream") }
        assert_response :created
        assert_equal "image/png", json["content_type"], "extension should win over octet-stream"

        # A .heic upload is accepted and stored, but flagged so the client can
        # warn that no browser will render it.
        heic = Rails.root.join("tmp/photo.heic")
        FileUtils.cp(Rails.root.join("test/fixtures/files/cover.png"), heic)
        post api_v1_uploads_url, params: { file: Rack::Test::UploadedFile.new(heic, "application/octet-stream") }
        assert_response :created
        assert_equal "image/heic", json["content_type"]
        refute json["web_renderable"]
      ensure
        FileUtils.rm_f(Rails.root.join("tmp/photo.heic"))
      end

      test "an uploaded URL round-trips as a campaign cover" do
        post api_v1_uploads_url, params: { file: png }
        uploaded = json["url"]

        post api_v1_campaigns_url, as: :json, params: { campaign: {
          name: "Uploaded cover", description: "Cover came from a dropped file.",
          value: 500.0, status: "active", asset_urls: [ uploaded ], organizations_id: 1
        } }
        assert_response :created
        assert_equal uploaded, json["asset_urls"].first, "the upload URL should be the cover"
      end
    end
  end
end
