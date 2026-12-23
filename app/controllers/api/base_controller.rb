module Api
  # JSON-only base. Inherits ActionController::API rather than ApplicationController
  # so the browser-version gate, CSRF token and cookie middleware stay out of the
  # way of cross-origin requests from the React frontends.
  class BaseController < ActionController::API
    rescue_from ActiveRecord::RecordNotFound do |error|
      render json: { error: "not_found", message: error.message }, status: :not_found
    end

    rescue_from ActiveRecord::RecordInvalid do |error|
      render json: { error: "invalid", messages: error.record.errors.full_messages },
             status: :unprocessable_content
    end
  end
end
