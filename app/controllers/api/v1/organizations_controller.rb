module Api
  module V1
    class OrganizationsController < Api::BaseController
      # GET /api/v1/organizations
      def index
        render json: Organization.order(:name).map { |o| { id: o.id, name: o.name } }
      end
    end
  end
end
