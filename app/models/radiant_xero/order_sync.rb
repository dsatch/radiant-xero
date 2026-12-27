module RadiantXero
  # A payment the sync found for an order's invoice.
  class OrderSync < ActiveRecord::Base
    self.table_name = "xero_order_syncs"

    belongs_to :payment_sync, foreign_key: :xero_sync_id, counter_cache: :xero_order_syncs_count
    belongs_to :order, class_name: "RadiantMembershipManager::Order"
  end
end
