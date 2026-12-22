class CreateAdminSessions < ActiveRecord::Migration[8.1]
  def change
    create_table :admin_sessions do |t|
      t.references :admin, null: false, foreign_key: { on_delete: :cascade }
      # SHA-256 of the token. The token itself is only ever sent to the client.
      t.string :token_digest, null: false
      t.datetime :expires_at, null: false

      t.timestamps
    end

    add_index :admin_sessions, :token_digest, unique: true
  end
end
