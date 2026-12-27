# Xero's tables. An existing site has them already, from the old extension
# (xero_syncs, xero_order_syncs) or the membership manager, which made them
# until 27 December 2026: each is made only where it's missing, so its rows
# stay where they are. An order's invoice id and needs-update flag are the
# membership manager's (orders.xero_id, orders.needs_xero_update).
class CreateXeroTables < ActiveRecord::Migration[8.0]
  def up
    create_table :xero_syncs do |t|
      t.datetime :completed_at
      t.integer :xero_order_syncs_count
      t.timestamps null: true
    end unless table_exists?(:xero_syncs)

    create_table :xero_order_syncs do |t|
      t.integer :xero_sync_id
      t.integer :order_id
      t.string :xero_invoice_id
      t.string :xero_payment_id
      t.text :description
      t.timestamps null: true
    end unless table_exists?(:xero_order_syncs)

    # One row: the connection to the organisation's Xero, its tokens
    # encrypted (Active Record encryption, keys in Rails credentials).
    create_table :xero_connections do |t|
      t.string :tenant_id
      t.text :access_token
      t.text :refresh_token
      t.integer :expires_at # seconds since 1970, as Xero gives it
      t.timestamps
    end unless table_exists?(:xero_connections)

    add_column :readers, :xero_id, :string unless column_exists?(:readers, :xero_id)
  end

  # They hold an organisation's records: they stay.
  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
