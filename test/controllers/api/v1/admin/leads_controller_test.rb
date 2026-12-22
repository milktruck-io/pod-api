require "test_helper"

module Api
  module V1
    module Admin
      class LeadsControllerTest < ActionDispatch::IntegrationTest
        setup do
          @lead = leads(:outreach)
          @headers = { "Authorization" => "Bearer #{AdminSession.start!(admins(:dana)).token}" }
        end

        def json
          JSON.parse(response.body)
        end

        test "every action needs a signed-in admin" do
          expired = AdminSession.start!(admins(:marcus))
          expired.update!(expires_at: 1.minute.ago)

          [ {}, { "Authorization" => "Bearer nope" }, { "Authorization" => "Bearer #{expired.token}" } ].each do |headers|
            assert_no_difference("Lead.kept.count") do
              [
                [ :get, api_v1_admin_leads_url ],
                [ :get, api_v1_admin_lead_url(@lead) ],
                [ :post, api_v1_admin_leads_url ],
                [ :patch, api_v1_admin_lead_url(@lead) ],
                [ :delete, api_v1_admin_lead_url(@lead) ],
                [ :post, restore_api_v1_admin_lead_url(@lead) ],
                [ :post, revert_api_v1_admin_lead_url(@lead) ]
              ].each do |verb, url|
                # dup: a JSON GET adds a method override to the hash it is given.
                public_send(verb, url, headers: headers.dup, params: { lead: { name: "Nope", lead_type: "creator" } }, as: :json)
                assert_response :unauthorized, "#{verb} #{url}"
                assert_equal verb.to_s.upcase, request.request_method
                assert_equal %w[error messages], json.keys
              end
            end
          end
        end

        test "index lists the board, most recently moved first, without removed leads" do
          leads(:closed).remove!
          @lead.update!(stage: "signed_up")

          get api_v1_admin_leads_url, headers: @headers

          assert_response :success
          assert_equal Lead.board.ids, json.map { |l| l["id"] }
          assert_equal @lead.id, json.first["id"]
          refute_includes json.map { |l| l["id"] }, leads(:closed).id
        end

        test "create adds a lead in outreach" do
          assert_difference("Lead.count", 1) do
            post api_v1_admin_leads_url, headers: @headers, as: :json,
                 params: { lead: { name: " Garage Theory ", lead_type: "creator", niche: "Cars", contact: "Will", notes: "" } }
          end

          assert_response :created
          assert_equal [ "Garage Theory", "Cars", "outreach", "Will", nil ], json.values_at("name", "niche", "stage", "contact", "notes")
        end

        test "create reports validation errors as messages" do
          assert_no_difference("Lead.count") do
            post api_v1_admin_leads_url, headers: @headers, as: :json, params: { lead: { name: "", lead_type: "fan" } }
          end

          assert_response :unprocessable_content
          assert_includes json["messages"], "Name can't be blank"
          assert_includes json["messages"], "Lead type is not included in the list"
        end

        test "changing stage moves the card and stamps the date" do
          patch api_v1_admin_lead_url(@lead), headers: @headers, as: :json, params: { lead: { stage: "signed_up" } }

          assert_response :success
          assert_equal "signed_up", json["stage"]
          assert_not_nil json["signed_up_at"]
          assert_equal @lead.name, json["name"], "other fields should survive a move"
        end

        test "an unknown stage is refused" do
          patch api_v1_admin_lead_url(@lead), headers: @headers, as: :json, params: { lead: { stage: "won" } }

          assert_response :unprocessable_content
          assert_equal "outreach", @lead.reload.stage
        end

        test "dates can't be set by the client" do
          patch api_v1_admin_lead_url(@lead), headers: @headers, as: :json,
                params: { lead: { name: "Renamed", closed_at: "2020-01-01", removed_at: "2020-01-01" } }

          assert_response :success
          assert_equal "Renamed", @lead.reload.name
          assert_nil @lead.closed_at
          assert_nil @lead.removed_at
        end

        test "a removed lead is gone until it is restored" do
          assert_no_difference("Lead.count") do
            delete api_v1_admin_lead_url(@lead), headers: @headers
          end
          assert_response :no_content

          get api_v1_admin_lead_url(@lead), headers: @headers
          assert_response :not_found
          patch api_v1_admin_lead_url(@lead), headers: @headers, as: :json, params: { lead: { name: "Edit" } }
          assert_response :not_found

          post restore_api_v1_admin_lead_url(@lead), headers: @headers
          assert_response :success
          get api_v1_admin_lead_url(@lead), headers: @headers
          assert_response :success
          assert_equal @lead.stage, json["stage"]
        end

        test "reverting a move puts back the old stage, dates and place on the board" do
          lead = leads(:closed)
          get api_v1_admin_leads_url, headers: @headers
          before = json
          old = before.find { |l| l["id"] == lead.id }

          travel 1.hour do
            patch api_v1_admin_lead_url(lead), headers: @headers, as: :json, params: { lead: { stage: "outreach" } }
            assert_nil json["closed_at"]

            post revert_api_v1_admin_lead_url(lead), headers: @headers, as: :json,
                 params: { lead: old.slice("stage", "signed_up_at", "closed_at", "stage_changed_at") }
            assert_response :success
            get api_v1_admin_leads_url, headers: @headers
          end

          assert_equal before.map { |l| l.except("updated_at") }, json.map { |l| l.except("updated_at") }
        end

        test "niche can be edited and reverted" do
          patch api_v1_admin_lead_url(@lead), headers: @headers, as: :json, params: { lead: { niche: "True crime" } }
          assert_response :success
          assert_equal "True crime", json["niche"]

          post revert_api_v1_admin_lead_url(@lead), headers: @headers, as: :json, params: { lead: { niche: "History" } }
          assert_response :success
          assert_equal "History", @lead.reload.niche
        end

        test "revert still validates" do
          post revert_api_v1_admin_lead_url(@lead), headers: @headers, as: :json,
               params: { lead: { name: "", stage_changed_at: nil } }

          assert_response :unprocessable_content
          assert_includes json["messages"], "Name can't be blank"
          assert_includes json["messages"], "Stage changed at can't be blank"
        end

        test "a request without lead fields is a 400" do
          post api_v1_admin_leads_url, headers: @headers, as: :json, params: {}
          assert_response :bad_request
        end
      end
    end
  end
end
