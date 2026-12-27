require "xero-ruby"
require "radiant_membership_manager"

require "radiant_xero/version"

# Xero for the membership manager: its orders sent to Xero as invoices, and
# marked paid from the payments recorded there. The rules are plain Ruby,
# here; the engine connects them to Xero, the orders and the admin.
module RadiantXero
  class Error < StandardError; end
end

require "radiant_xero/settings"
require "radiant_xero/invoice_builder"
require "radiant_xero/payment_methods"
require "radiant_xero/sync"
require "radiant_xero/accounts"
require "radiant_xero/engine" if defined?(Rails::Engine)
