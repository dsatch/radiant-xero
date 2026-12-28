module RadiantXero
  # What the engine does with Xero (the rules are Sync's and
  # InvoiceBuilder's): sending orders as invoices, finding or making
  # a reader's contact, and the payment sync. Ported from Order's
  # create_xero_invoice and update_xero_invoice, ReaderMixin#get_contact_id,
  # XeroSync#sync_orders, XeroOrderSync#update_order and
  # Admin::Xero::OrdersController#sync (the same on both sites), with the
  # changes decided on 17 December 2026 (see Sync).
  class Invoicing
    # The pause between payments in a sync, so Xero's limit of 60 calls a
    # minute isn't reached (the old sync slept 2 seconds per order).
    class_attribute :pause_seconds, default: Sync::PAUSE_SECONDS

    attr_reader :api, :organisation

    def initialize(api: Api.new, organisation: RadiantMembershipManager.organisation)
      @api = api
      @organisation = organisation
    end

    # The orders still to send, oldest first: never sent or changed since,
    # with an amount, from the invoices-since day.
    def unsynced_orders
      orders = RadiantMembershipManager::Order.unscope(:order).not_in_accounts.includes(:subscription).order(:created_at).to_a
      ids = Sync.unsynced(orders.map { sync_order(_1) }, since: Settings.invoices_since).map(&:id)
      orders.select { ids.include?(_1.id) }
    end

    # Whether an order is one to send.
    def to_send?(order) = Sync.unsynced([sync_order(order)], since: Settings.invoices_since).any?

    # Sends every order still to send, as the orders page's button did.
    # Gives [:notice or :error, message].
    def send_unsynced
      orders = unsynced_orders
      orders.each { send_order(_1) }
      Sync.sync_message(sent: orders.size, still_unsynced: unsynced_orders.size)
    end

    # Sends one order: a new invoice, or its invoice brought up to date.
    # Whether it worked; a failure is logged and leaves the order to send
    # again, as before.
    def send_order(order)
      before = sync_order(order)
      sent = begin
        Sync.action(before) == :update ? update_invoice(order) : create_invoice(order)
        true
      rescue Api::Error, InvoiceBuilder::MissingAccountCode, ArgumentError => e
        Rails.logger.warn("Order #{order.id} wasn't sent to Xero: #{e.message}")
        false
      end
      order.update_columns(needs_xero_update: Sync.needs_xero_update_after(before, succeeded: sent))
      sent
    end

    # The reader's Xero contact: the one they have, one in Xero with
    # their name and email, or a new one. Kept on the reader.
    def contact_id_for(reader)
      return reader.xero_id if reader.xero_id.present?

      details = contact_details(reader)
      found = Sync.matching_contact(api.contacts(Sync.contact_search(details)), details)
      contact_id = found&.contact_id || api.create_contact(Sync.new_contact(details))
      reader.update_columns(xero_id: contact_id)
      contact_id
    end

    # The weekly payment sync (PaymentSync, before): payments recorded in Xero
    # since the last sync that finished started, each matched to its
    # order's invoice, and the order marked paid once the invoice is fully
    # paid, unless it's paid already. Gives the sync, finished; a sync
    # that failed part way is left unfinished, with what it found so far.
    def sync_payments(pause: pause_seconds)
      since = Sync.payments_since(PaymentSync.completed.first&.created_at, now: Time.current)
      sync = PaymentSync.create!
      payments = api.payments_since(since)
      orders = RadiantMembershipManager::Order.unscope(:order).where(xero_id: payments.map(&:invoice_id)).index_by(&:xero_id)
      payments.each_with_index do |payment, index|
        sleep(pause) if index.positive? && pause.positive?
        order = orders[payment.invoice_id] or next
        payment = payment.with(account_code: api.payment_account_code(payment.payment_id))
        Sync.matches([payment], orders_by_xero_id: { payment.invoice_id => sync_order(order) },
                                fully_paid_on: ->(invoice_id) { api.fully_paid_on(invoice_id) },
                                methods: Settings.payment_methods).each do |match|
          Rails.logger.info("Synchronizing Xero invoice #{match.invoice_id} to order #{order.id}")
          sync.order_syncs.create!(order:, xero_payment_id: match.payment_id, xero_invoice_id: match.invoice_id)
          order.paid!(match.pay[0], on: match.pay[1]) if match.pay
        end
      end
      sync.update!(completed_at: Time.current)
      sync
    end

    private

    def create_invoice(order)
      reader = order.reader or raise ArgumentError, "the order has no member"
      # To whoever pays, which may be somebody else (the membership
      # manager's Paying); the reference is still the member's.
      reference = I18n.t(order.payer ? "radiant_xero.payer_invoice_reference" : "radiant_xero.invoice_reference", id: reader.member_number, name: reader.name)
      invoice = builder.build(draft(order), term: term(order), contact_id: contact_id_for(order.bill_to), invoice_number: order.id,
                                                  reference:,
                                                  today: (order.created_at || Time.current).to_date)
      raise ArgumentError, "the order has no lines" if invoice.line_items.empty?

      order.update_columns(xero_id: api.create_invoice(invoice))
    end

    # The order's invoice, changed to match it: its lines, and when it's
    # due. Its date and contact are left as they are.
    def update_invoice(order)
      invoice = builder.update(XeroRuby::Accounting::Invoice.new(invoice_id: order.xero_id), draft(order),
                               term: term(order), updated_on: order.updated_at || Time.current, today: Date.current)
      raise ArgumentError, "the order has no lines" if invoice.line_items.empty?

      api.update_invoice(invoice)
    end

    def builder = InvoiceBuilder.new(financial_year: organisation.financial_year)
    def draft(order) = RadiantMembershipManager::OrderDraft.new(order.order_lines.map(&:to_rule))

    def term(order)
      sub = order.subscription or raise ArgumentError, "the order has no subscription"
      RadiantMembershipManager::Term.new(begins_on: sub.begins_on, expires_on: sub.expires_on)
    end

    def sync_order(order)
      Sync::Order.new(id: order.id, xero_id: order.xero_id.presence, needs_xero_update: order.needs_xero_update,
                      amount: order.amount, created_at: order.created_at, paid_on: order.paid_on)
    end

    def contact_details(reader)
      Sync::Reader.new(**Sync::Reader.members.to_h { [_1, reader.public_send(_1)] })
    end
  end
end
