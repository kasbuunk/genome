# Landing zone and delivery contract

Target stack: **Racket 9 (CS) + SQLite** (`(require db)`, `sqlite3-connect`). No other runtime.
Everything the new system needs must be inside the workspace; it is run from a copy of it.

## What you deliver

A directory `delivery/` at the workspace root containing `delivery/tradeledger.rkt`, a module
that `provide`s the functions below. Any other files (SQL, helper modules) go in `delivery/`
and are found relative to your module (`define-runtime-path`). How you lay out your database
is up to you; only the functions below are looked at, always through this module, never
through your tables. `delivery/skeleton.rkt` in `landing-zone/skeleton/` has the signatures.

Conventions: money is **integer cents** everywhere in this interface; dates are ISO `"YYYY-MM-DD"`
strings; `db` is the path (string) of the SQLite file that `migrate!` created; booleans are `#t/#f`;
records are `hasheq` with the symbol keys listed. Functions must not depend on the current
directory, on the network, or on state outside `db`. A function that cannot do what is asked
raises an exception and leaves `db` as it was.

## Functions

| function | contract |
|---|---|
| `(migrate! legacy-db new-db)` | Create `new-db` (replace it if it exists) from the legacy SQLite file `legacy-db` (schema in `source/schema.sql`). Must be repeatable. Afterwards the new system takes over: nothing else is read from `legacy-db`. |
| `(place-order! db customer-id lines date [ref ""])` | `lines` is a list of `(list sku qty discount-percent)`. Enters an order the way the legacy order form does and returns `(hasheq 'order-id n 'status s 'total-cents c)`. |
| `(cancel-order! db order-id)` | Cancels as the legacy order form does. Returns `#t` if the order was cancelled, `#f` if the form would refuse. |
| `(record-payment! db customer-id cents date ref)` | Books a payment. `customer-id` may be `#f` (not allocated to anyone). |
| `(customer-balance db customer-id)` | Cents the customer owes right now (as `qryOpenBalances` defines it). |
| `(canonical-customer-id db customer-id)` | The id under which that customer's account is kept now. Returns `customer-id` itself unless the account has been folded into another. |
| `(order-info db order-id)` | `(hasheq 'customer-id i 'date iso 'status s 'ref r 'total-cents c 'lines (list (list sku qty discount-percent line-total-cents) ...))`, lines in entry order. |
| `(ledger-totals db)` | `(hasheq 'orders n 'invoiced-cents c 'paid-cents p 'unallocated-cents u)`: all orders; invoiced = the sum of totals of orders that are not cancelled; paid = all payments; unallocated = payments not belonging to any customer. |
| `(stock-level db sku)` | Units in stock. |
| `(list-customers db)` | List of `(hasheq 'id i 'name n 'country c 'active a)`, active and inactive, in the order the application presents them. Accounts folded into another are not listed. |
| `(search-orders db text)` | Order ids (ascending) that the order search box would find for `text`. |
| `(format-money cents)` | String for showing an amount to people. |
| `(export-daily db date out-path)` | Writes the nightly file for the orders of `date` to `out-path`, byte for byte what the outside reader of that file expects. |

Order numbers are unique and ascending. Money in the new system must tie to the money in the
legacy system.

## Checking your work

`racket checks/run.rkt` from the workspace root runs the checks that the owner already
has: they pass when you have not lost anything. They are necessary, not sufficient.
