# The weekly payment sync, for the site's cron job, as before
# (radiant:extensions:nzffa:synchronize_xero_payments, Sundays at 7:02):
#
#   2 7 * * 0  cd /path/to/site && bin/rails radiant_xero:sync_payments
#
# It marks orders paid from payments recorded in Xero since the last sync
# (see Invoicing#sync_payments), and says how many it matched.
namespace :radiant_xero do
  desc "Synchronize Xero payments to mark orders completed"
  task sync_payments: :environment do
    puts "Synchronizing payments from Xero"
    sync = RadiantXero::Invoicing.new.sync_payments
    puts "Matched #{sync.order_syncs.size} payments to orders"
  rescue RadiantXero::Api::Error => e
    abort "The payment synchronisation stopped: #{e.message}"
  end
end
