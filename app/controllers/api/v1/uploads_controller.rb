module Api
  module V1
    # Receives an image dropped or browsed in the campaign wizard's Assets step
    # and hands back a URL.
    #
    # Returning a plain URL is deliberate: campaign.asset_urls is an ordered list
    # of image URLs and its first entry is the marketplace cover. An uploaded file
    # and a pasted link therefore have one single representation downstream, so
    # the cover selector, the marketplace card and the manage-campaigns row all
    # keep working without knowing where an image came from.
    class UploadsController < Api::BaseController
      MAX_BYTES = 10.megabytes

      # Formats a browser will actually render in an <img>. HEIC/HEIF and TIFF are
      # accepted because the design calls for them, but they are flagged back to
      # the client: with no libvips/ImageMagick on the box we cannot transcode
      # them, and Chrome will not display them.
      WEB_RENDERABLE = %w[image/png image/jpeg image/webp image/avif image/gif image/svg+xml].freeze
      ACCEPTED = (WEB_RENDERABLE + %w[image/heic image/heif image/tiff]).freeze

      # POST /api/v1/uploads  (multipart, field name: file)
      def create
        file = params[:file]

        return render_error("No file was sent.") if file.blank? || !file.respond_to?(:content_type)

        content_type = normalize(file)
        return render_error("#{content_type} isn't an image we accept.") unless ACCEPTED.include?(content_type)
        return render_error("That file is larger than 10 MB.") if file.size > MAX_BYTES

        blob = ActiveStorage::Blob.create_and_upload!(
          io: file.tempfile,
          filename: file.original_filename,
          content_type: content_type
        )

        render json: {
          url: rails_blob_url(blob, host: request.base_url),
          filename: blob.filename.to_s,
          byte_size: blob.byte_size,
          content_type: content_type,
          # The client dims and labels anything it cannot preview.
          web_renderable: WEB_RENDERABLE.include?(content_type)
        }, status: :created
      end

      private

      # Browsers often send HEIC as an empty or octet-stream type, so fall back
      # to the extension before rejecting it.
      def normalize(file)
        declared = file.content_type.to_s
        return declared if declared.start_with?("image/")

        case File.extname(file.original_filename.to_s).downcase
        when ".heic" then "image/heic"
        when ".heif" then "image/heif"
        when ".png" then "image/png"
        when ".jpg", ".jpeg" then "image/jpeg"
        when ".webp" then "image/webp"
        when ".avif" then "image/avif"
        when ".gif" then "image/gif"
        when ".tif", ".tiff" then "image/tiff"
        else declared.presence || "application/octet-stream"
        end
      end

      def render_error(message)
        render json: { error: "invalid", messages: [ message ] }, status: :unprocessable_content
      end
    end
  end
end
