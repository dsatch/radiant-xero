require "radiant/extension"

module RadiantXero
  # Xero as a Radiant extension (Dean, 27 December 2026; it was part of the
  # membership manager). Installing it makes Xero the membership manager's
  # accounting system.
  class Engine < Rails::Engine
    include Radiant::Extension

    extension_name "Xero"
    description    "Sends membership orders to Xero as invoices, and marks them paid from Xero's payments."
    version        RadiantXero::VERSION
    url            "https://github.com/dsatch/radiant-xero"

    initializer "radiant_xero.accounts" do
      RadiantMembershipManager::Accounting.use(Accounts.new)
    end

    # The Xero page (Readers → Xero), at the addresses it had, ahead of
    # Radiant's own routes as the membership manager's are; a sync's page is
    # /admin/readers/xero/:id, and the sign-in comes back to
    # Api::CALLBACK_PATH.
    initializer "radiant_xero.routes" do |app|
      app.routes.prepend do
        scope "admin", module: "radiant_xero/admin", as: "admin" do
          resources :xero, only: %i[index show], path: "readers/xero" do
            collection do
              get :connect
              get :callback
              post :send_orders
              post :sync_payments
            end
          end
          post "readers/:reader_id/xero_contact", to: "xero#reader_contact", as: :reader_xero_contact
        end
      end
    end

    nav "Readers" do |tab|
      tab.add_item "Xero", "/admin/readers/xero"
    end

    config.to_prepare do
      RadiantXero::Settings.register
      RadiantXero::Engine.add_admin_regions
    end

    # The reader's Xero contact, after their membership fields.
    CONTACT = "radiant_xero/admin/readers/contact"

    def self.add_admin_regions(admin = ::Radiant::AdminUI.instance)
      RadiantReader::Regions.install(admin)
      form = admin.reader.edit
      form.add(:form, CONTACT, after: "radiant_membership_manager/admin/readers/form_additions") unless form.form.include?(CONTACT)
    end
  end
end
