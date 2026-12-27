require "date"

module RadiantXero
  # Xero's settings in Radiant, defined when the site starts and shown under
  # Xero on the reader's settings page. Both may be blank, so neither has a
  # default to store. They keep the names they had in the membership
  # manager, so a site's settings stay as they are. The Xero app's client id
  # and secret are secrets, so they're in the site's encrypted credentials,
  # not here.
  #
  # Needs nothing loaded but the payment methods' names, which it reads when
  # it's asked.
  module Settings
    INVOICES_SINCE = "membership.xero.invoices_since"
    PAYMENT_METHODS = "membership.xero.payment_methods"
    KEYS = [INVOICES_SINCE, PAYMENT_METHODS].freeze

    module_function

    def notes
      { INVOICES_SINCE => "The first day whose orders are sent to Xero as invoices, such as 2020-01-01. Blank: every order",
        PAYMENT_METHODS => "How a payment recorded in Xero was made, by the bank account it went into: one Xero account code " \
                           "and payment method per line, such as 1-1000 = Direct Debit. Payments into other accounts count as " \
                           "Credit Card. Methods: #{methods.join(', ')}" }
    end

    def methods = RadiantMembershipManager::OrderPayment::METHODS

    # What's wrong with a setting's value, or nil.
    def problem(key, value)
      value = value.to_s.strip
      return if value.empty?

      case key
      when INVOICES_SINCE
        "must be a date as year-month-day, such as 2020-01-01" unless
          value.match?(/\A\d{4}-\d{2}-\d{2}\z/) && Date.valid_date?(*value.split("-").map(&:to_i))
      when PAYMENT_METHODS
        "must be one Xero account code and payment method per line, such as 1-1000 = Direct Debit, the method one of " \
        "#{methods.join(', ')}" unless by_account_code(value).all? { |code, method| !code.to_s.empty? && methods.include?(method) }
      end
    end

    # Adds the definitions, leaving any another extension made first.
    def register(definitions = ::Radiant::Config.definitions)
      notes.each do |key, about|
        next if definitions[key] && !definitions[key].empty?

        definitions[key] = ::Radiant::Config::Definition.new(
          notes: about, definer: "radiant_xero",
          validate_with: lambda do |config|
            message = problem(key, config.value)
            config.errors.add(:value, message) if message
          end
        )
      end
    end

    # The first day whose orders are sent to Xero, or nil for every order.
    def invoices_since(value = ::Radiant::Config[INVOICES_SINCE])
      value.to_s.strip.then { _1.empty? ? nil : Date.iso8601(_1) }
    end

    # How payments recorded in Xero were made, by the account they went
    # into. The old code had one organisation's accounts written in; every
    # other account counted as Credit Card, as it still does.
    def payment_methods(value = ::Radiant::Config[PAYMENT_METHODS])
      PaymentMethods.new(by_account_code: by_account_code(value).to_h)
    end

    def by_account_code(value)
      value.to_s.lines.map(&:strip).reject(&:empty?).map { |line| line.split("=", 2).map(&:strip) }
    end
  end
end
