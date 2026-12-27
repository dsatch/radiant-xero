# radiant_xero

Xero for the [Radiant membership manager](https://github.com/dsatch/Radiant-membership-manager-extension).
It sends membership orders to Xero as invoices, and marks them paid from
the payments recorded there.

It's a Radiant extension. Installing it makes Xero the membership
manager's accounting system. An organisation with another system, or none,
leaves it out, and nothing in the membership manager mentions Xero.

## What it does

- **Invoices.** A new order is sent to Xero as it's made, with the
  member's Xero contact: theirs, one with the same name and email, or a
  new one. An order that can't be sent is still made, and waits on the
  Xero page. An order changed since it was sent has its invoice brought up
  to date. Each line's account code comes from the level, levy or product
  in the membership manager, with a second code for payments in advance.
- **Payments.** The payment sync looks for payments recorded in Xero since
  the last sync finished (a week back the first time). It marks an order
  paid once its invoice is fully paid, with the date, and the payment
  method its bank account gives.
- **The Xero page** (Readers → Xero, `/admin/readers/xero`): whether the
  connection works, with a link to sign in when it doesn't; the orders
  still to send, and a button to send them; and the payment syncs, and a
  button to run one. Administrators only.
- **A reader's page** in the admin shows their Xero contact, with a link
  to fetch it while they have none.
- **Guided setup** says how to connect Xero, then asks which day to send
  invoices from.

## Setting it up

1. Add it to the site's Gemfile:

   ```ruby
   gem "radiant_xero", github: "dsatch/radiant-xero", branch: "rails8"
   ```

   and run the migrations, which make Xero's tables where they're missing.
2. Create an app in Xero's developer portal, with the redirect URI
   `https://<the site>/admin/readers/xero/callback`.
3. Put its client id and secret in the site's encrypted Rails credentials,
   as `xero: { client_id:, client_secret: }`. The connection's tokens are
   kept encrypted in the database, so the credentials need
   `active_record_encryption` keys too (`bin/rails db:encryption:init`
   makes them).
4. Sign in once from the Xero page, as someone who can use the
   organisation's Xero.
5. In Settings → Readers → Membership administration → Xero, set:
   - `membership.xero.payment_methods`: how a payment was made, from the
     bank account it went into, one per line, such as
     `1-1000 = Direct Debit`. Payments into other accounts count as Credit
     Card.
   - `membership.xero.invoices_since`: the first day whose orders go to
     Xero, such as `2020-01-01`. Blank sends every order.
6. Run the payment sync each week from cron:

   ```
   2 7 * * 0  cd /path/to/site && bin/rails radiant_xero:sync_payments
   ```

A site that had the membership manager's own Xero pages keeps its tables,
settings, connection and page addresses. Only the task's name changes: it
was `radiant_membership_manager:xero:sync_payments`.

## Where it came from

The rules are ported from NZFFA's Xero admin controllers, XeroSync,
XeroOrderSync, and Order's and ReaderMixin's Xero methods, with Xero's
official `xero-ruby` SDK in place of `xeroizer`. Five changes were decided
on 17 December 2026:

- the payment sync marks only unpaid orders paid (the old one paid an order again whenever its invoice showed paid in Xero, so an order paid online whose payment the office then recorded in Xero sent its donation receipt and products email again and became a Cheque or Direct Debit payment);
- sending an order to Xero clears its "needs update" flag (nothing cleared it, so a changed order was sent again, and reported as failed, every time);
- a reader's existing Xero contact is used only when both name and email match (the old code used the first contact with the same name, so members who shared a name shared a contact, and a name with a double quote in it broke the search);
- the connection's tokens are kept encrypted in the database, not written into `config/application.yml`; the Xero app's client id and secret go in Rails' encrypted credentials;
- the first day whose orders go to Xero is a setting (`membership.xero.invoices_since`), where the old code had 2020 written in.

The three old Xero pages are one, as decided on 21 December 2026. Sending
orders and running a sync are buttons, not links. A failed sign-in, sync or
send says why, in Xero's own words. The sign-in checks that Xero sent back
the request it was given. The sync pauses 2 seconds between payments, not
orders, to stay under Xero's limit. On 27 December 2026 it moved here from
the membership manager.

## Tests

```bash
bundle exec rake
```

The rules' tests run the old code, copied in `test/legacy/nzffa`, beside
the new. Then `rake test:rails` boots Radiant with the membership manager
and tests the pages, the sync and guided setup against a stand-in for Xero.
Nothing talks to Xero itself.

## Acknowledgements

The original was part of the membership extension made for the New Zealand
Farm Forestry Association by Dean Satchell, Robert Guthrie, Craig Ambrose
and Benny Degezelle. Rails 8 version by Dean Satchell.

## Licence

MIT. See [LICENSE](LICENSE). The original is copyright (c) 2011-2016 NZFFA.
