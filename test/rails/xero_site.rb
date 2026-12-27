module RadiantXero
  # A small organisation in New Zealand, for the tests of the pages: a
  # member, a branch, a level, an admin levy and a product, and signing in
  # to Radiant's admin. Test credentials, made here.
  module XeroSite
    M = RadiantMembershipManager

    def settings(values) = values.each { |key, value| Radiant::Config[key] = value }
    def group(name, parent = nil) = RadiantReader::Group.create!(name:, parent_id: parent&.id)

    def an_organisation
      Layout.create!(name: "Member", content: "<html><r:title /><r:content /></html>")
      settings("reader.layout" => "Member", "email.name" => "Members", "email.address" => "office@example.nz",
               "membership.name" => "Growers Association", "membership.short_name" => "Growers",
               "membership.features.levels?" => "true", "membership.features.main_group?" => "true")
      members = group("Members")
      @waikato = group("Waikato", group("Branches", members))
      settings("membership.members_group_id" => members.id.to_s)
      { "0-10" => ["0 - 10ha", 61, "level", false], "admin" => ["Admin levy", 40, "add_on", true] }.each do |key, (name, price, kind, required)|
        M::LevelRecord.create!(key:, name:, annual_price: price, kind:, required:, current_account_code: "4-1400", active: true)
      end
      M::SubscriptionGroupRecord.create!(group_id: @waikato.id, annual_levy: 25, current_account_code: "4-1610")
      @ann = RadiantReader::Reader.create!(forename: "Ann", surname: "Smith", name: "Ann Smith", email: "ann@example.nz", password: "Pinewood7",
                                           password_confirmation: "Pinewood7", post_line1: "1 Pine Road", post_city: "Hamilton",
                                           postcode: "3200", activated_at: Time.current)
    end

    def paid_subscription(begins_on:, expires_on:, paid_on:, **choices)
      sub = M::Subscription.new(reader: @ann, begins_on:, expires_on:)
      sub.choices = choices
      sub.save!
      form = M::MemberSubscriptions::Form.new(begins_on:, expires_on:, choices: sub.choices)
      order = M::Order.new(subscription: sub)
      order.lines_from(M::Pricing.new.quote(@ann, form).lines)
      order.update!(paid_on:, payment_method: paid_on && "Cheque")
      sub
    end

    def admin_sign_in(login = "admin", admin: true)
      ::User.create!(name: login.capitalize, login:, email: "#{login}@example.nz", password: "Rimu-2026",
                     password_confirmation: "Rimu-2026", admin:) unless ::User.exists?(login:)
      post "/admin/login", params: { username_or_email: login, password: "Rimu-2026" }
      assert_response :redirect, "signed in to the admin"
    end
  end
end
