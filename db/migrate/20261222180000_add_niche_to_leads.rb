class AddNicheToLeads < ActiveRecord::Migration[8.1]
  def change
    # What the show or brand is about, e.g. "True crime". Free text.
    add_column :leads, :niche, :string
  end
end
