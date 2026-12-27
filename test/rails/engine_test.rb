require "rails/test_helper"
require_relative "../support/fake_xero"
require_relative "xero_site"

module RadiantXero
  # Installed, Xero is the membership manager's accounting system: its
  # settings, its part of guided setup, its tables, and the reader page.
  class EngineTest < ActionDispatch::IntegrationTest
    include XeroSite

    GUIDE = "/admin/readers/setup/guide".freeze
    Accounting = RadiantMembershipManager::Accounting

    setup { @source = Api.credentials_source }
    teardown { Api.credentials_source = @source }

    test "Xero is the accounting system, and a Radiant extension" do
      assert_instance_of Accounts, Accounting.current
      assert_equal ["Xero", "Xero"], [Accounting.current.name, Engine.extension_name]
      Api.credentials_source = -> {}
      refute Accounting.current.ready?
      Api.credentials_source = -> { { client_id: "id", client_secret: "secret" } }
      assert Accounting.current.ready?
    end

    test "the settings, under Xero on the reader's settings page, refuse what can't be used" do
      assert_raises(ActiveRecord::RecordInvalid) { Radiant::Config["membership.xero.invoices_since"] = "1/1/2020" }
      assert_raises(ActiveRecord::RecordInvalid) { Radiant::Config["membership.xero.payment_methods"] = "1-1000 = Paypal" }
      settings("membership.xero.invoices_since" => "2020-01-01", "membership.xero.payment_methods" => "1-1000 = Direct Debit\n1-1180 = Cheque")
      admin_sign_in
      get "/admin/reader_settings"
      assert_response :ok
      assert_match(/1-1000 = Direct Debit<br ?\/?>1-1180 = Cheque/, response.body)
      get "/admin/reader_settings/edit?section=membership"
      assert_select "input[name=?][value=?]", "config[membership.xero.invoices_since]", "2020-01-01"
      assert_select "textarea[name=?]", "config[membership.xero.payment_methods]", /1-1180 = Cheque/
      assert_select "span.desc", /The first day whose orders are sent to Xero/
      assert_select "[name=?]", "config[membership.subscription_groups.tracking_category]"
      assert_no_match(/translation missing/i, response.body)
    end

    test "guided setup says how to connect Xero, then asks what it needs" do
      admin_sign_in
      answer = ->(question, **params) { put "#{GUIDE}/#{question}", params: { go: "next", **params } }
      Api.credentials_source = -> {}
      answer["organisation", name: "Growers Club"]
      answer["contact", website: "https://club.example.org", contact_email: "office@club.example.org"]
      answer["charge", charge: "website"]
      answer["approval", approval: "no"]
      answer["numbers", numbers: "no"]
      answer["kinds", kinds: "one"]
      answer["levels", rows: { "0" => { name: "Member", price: "20", code: "200" } }]
      answer["extra", extra: "no"]
      answer["groups", has_groups: "no"]
      answer["newsletter", has_newsletter: "no"]
      answer["emails"]
      answer["magazine", has_magazine: "no"]
      get "#{GUIDE}/paying"
      assert_response :ok
      assert_select "#guide_connect_accounts summary", /your accounts in Xero/
      assert_select "#guide_connect_accounts li", 4
      assert_select "#guide_connect_accounts li", %r{http://www.example.com/admin/readers/xero/callback}
      Api.credentials_source = -> { { client_id: "id", client_secret: "secret" } }
      answer["paying", pay_by: "later"]
      answer["tax", taxed: "no", currency: "NZD"]
      assert_redirected_to "#{GUIDE}/accounts"
      get "#{GUIDE}/accounts"
      assert_select "label[for=guide_xero_since]", "Send invoices from this date on"
      assert_no_match(/translation missing/i, response.body)
      answer["accounts", financial_year_end: "03-31", xero_since: "1 April"]
      assert_select "#guide_problems p", /Xero invoices since must be a date as year-month-day/
      answer["accounts", financial_year_end: "03-31", xero_since: "2027-04-01"]
      assert_redirected_to "#{GUIDE}/donations"
      assert_equal "2027-04-01", RadiantMembershipManager::SetupGuide.new.details.settings["membership.xero.invoices_since"]
    end

    test "a reader's Xero contact is shown on their page" do
      an_organisation
      @ann.update_columns(xero_id: "abc-123")
      admin_sign_in
      get "/admin/readers/#{@ann.id}/edit"
      assert_select "input#reader_xero_id[disabled][value=abc-123]"
      get "/admin/readers/new"
      assert_response :ok
      assert_select "a", { text: "Fetch from Xero..", count: 0 }
    end

    test "the tokens are stored encrypted" do
      Connection.create!(tenant_id: "t", access_token: "secret-access", refresh_token: "secret-refresh", expires_at: 1.hour.from_now.to_i)
      raw = ActiveRecord::Base.connection.select_one("SELECT access_token, refresh_token FROM xero_connections")
      refute_includes raw.values.join, "secret"
      assert_equal "secret-access", Connection.current.access_token
      assert Connection.current.active?
    end

    test "a site that has the tables keeps its rows" do
      require Engine.root.join("db/migrate/20261227000001_create_xero_tables").to_s
      PaymentSync.create!(completed_at: Time.current)
      CreateXeroTables.new.tap { _1.verbose = false }.migrate(:up)
      assert_equal 1, PaymentSync.count
      { PaymentSync => "xero_syncs", OrderSync => "xero_order_syncs", Connection => "xero_connections" }.each { |model, table| assert_equal table, model.table_name }
    end
  end
end
