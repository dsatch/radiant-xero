module RadiantXero
  # One run of the weekly payment sync, from the old XeroSync: when it
  # finished, and the payments it matched to orders. Invoicing runs
  # it, from the Xero page or the weekly task.
  class PaymentSync < ActiveRecord::Base
    self.table_name = "xero_syncs"

    has_many :order_syncs, foreign_key: :xero_sync_id
    default_scope { order(created_at: :desc) }
    scope :completed, -> { where.not(completed_at: nil) }
  end
end
