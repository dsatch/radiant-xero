module RadiantXero
  # Xero as the membership manager's accounting system: what it asks of one
  # (RadiantMembershipManager::Accounting::System).
  class Accounts < RadiantMembershipManager::Accounting::System
    def name = "Xero"
    def ready? = Api.configured?

    # A new order is sent as it's made, with a connection to Xero; one that
    # can't be sent waits on the Xero page.
    def order_made(order)
      return unless ready? && Connection.current

      invoicing = Invoicing.new
      invoicing.send_order(order) if invoicing.to_send?(order)
    end

    def settings = Settings::KEYS
    def multiline_settings = [Settings::PAYMENT_METHODS]
    def problem(key, value) = Settings.problem(key, value)

    def setup_fields = { "xero_since" => Settings::INVOICES_SINCE }
    def setup_partial = "radiant_xero/setup/fields"
    def connect_partial = "radiant_xero/setup/connect"
  end
end
