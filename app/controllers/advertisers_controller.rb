class AdvertisersController < ApplicationController
  before_action :set_advertiser, only: %i[ show edit update destroy ]

  # GET /advertisers or /advertisers.json
  def index
    @advertisers = Advertiser.all
  end

  # GET /advertisers/1 or /advertisers/1.json
  def show
  end

  # GET /advertisers/new
  def new
    @advertiser = Advertiser.new
  end

  # GET /advertisers/1/edit
  def edit
  end

  # POST /advertisers or /advertisers.json
  def create
    @advertiser = Advertiser.new(advertiser_params)

    respond_to do |format|
      if @advertiser.save
        format.html { redirect_to @advertiser, notice: "Advertiser was successfully created." }
        format.json { render :show, status: :created, location: @advertiser }
      else
        format.html { render :new, status: :unprocessable_content }
        format.json { render json: @advertiser.errors, status: :unprocessable_content }
      end
    end
  end

  # PATCH/PUT /advertisers/1 or /advertisers/1.json
  def update
    respond_to do |format|
      if @advertiser.update(advertiser_params)
        format.html { redirect_to @advertiser, notice: "Advertiser was successfully updated.", status: :see_other }
        format.json { render :show, status: :ok, location: @advertiser }
      else
        format.html { render :edit, status: :unprocessable_content }
        format.json { render json: @advertiser.errors, status: :unprocessable_content }
      end
    end
  end

  # DELETE /advertisers/1 or /advertisers/1.json
  def destroy
    @advertiser.destroy!

    respond_to do |format|
      format.html { redirect_to advertisers_path, notice: "Advertiser was successfully destroyed.", status: :see_other }
      format.json { head :no_content }
    end
  end

  private
    # Use callbacks to share common setup or constraints between actions.
    def set_advertiser
      @advertiser = Advertiser.find(params.expect(:id))
    end

    # Only allow a list of trusted parameters through.
    def advertiser_params
      params.require(:advertiser).permit(:name, :email, :password, :password_confirmation, :organization_id)
    end
end
