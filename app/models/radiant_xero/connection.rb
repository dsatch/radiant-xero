module RadiantXero
  # The connection to the organisation's Xero: one row, with the tokens Xero
  # gave when the office last signed in, encrypted. The old code wrote them
  # into config/application.yml. The Xero app's client id and secret are in
  # Rails credentials, not here.
  class Connection < ActiveRecord::Base
    self.table_name = "xero_connections"

    encrypts :access_token, :refresh_token

    def self.current = first

    def active?(now = Time.current) = Sync.active?(expires_at, now:)
  end
end
