## ADDED Requirements

### Requirement: Verified Afdian Webhook
The system SHALL verify Afdian asynchronous Webhooks before updating sponsorship orders or entitlements.

#### Scenario: Valid success Webhook
- **WHEN** Afdian calls the configured Webhook with a valid防伪 token, `data.type` equal to `order`, an order status indicating paid success, a non-empty `out_trade_no`, matching Afdian `plan_id`, matching amount, and a remark containing an active Danbo `sponsor_code`
- **THEN** the system records the sponsorship event and performs Afdian `query-order` confirmation before marking the order fulfilled or granting entitlement

#### Scenario: Webhook token is invalid
- **WHEN** the Webhook防伪 token is missing or invalid
- **THEN** the system records the event as rejected or anomalous where safe
- **AND** does not mark the order paid
- **AND** does not grant entitlement

#### Scenario: Webhook order cannot bind user
- **WHEN** the Webhook payload has no remark, an unknown sponsor code, an expired sponsor code, or a sponsor code bound to a different resolved order
- **THEN** the system stores the order as unbound or anomalous
- **AND** does not grant entitlement automatically

#### Scenario: Webhook amount or plan mismatch
- **WHEN** the Webhook amount or `plan_id` differs from the server-side Afdian plan mapping
- **THEN** the system records the event as anomalous
- **AND** does not grant entitlement automatically

### Requirement: Afdian Query Confirmation
The system SHALL confirm paid sponsorship orders with Afdian `query-order` before granting entitlement.

#### Scenario: Query confirms order
- **WHEN** the server queries Afdian by `out_trade_no` and receives a matching paid order for the expected creator, plan, amount, and remark sponsor code
- **THEN** the system records the confirmed sponsorship event, marks the order fulfilled, grants entitlement idempotently, and returns success to the caller

#### Scenario: Query cannot confirm payment
- **WHEN** the Afdian query fails, returns no matching order, returns unpaid status, or returns mismatched plan, amount, creator, order number, or remark
- **THEN** the order remains pending, unbound, closed, or anomalous according to retry policy
- **AND** no entitlement is granted

#### Scenario: Query signature is generated
- **WHEN** the server calls Afdian `query-order`
- **THEN** it signs the request with server-held `AFDIAN_API_TOKEN`, current timestamp, `AFDIAN_CREATOR_USER_ID`, and the JSON params according to Afdian open API rules
- **AND** it never exposes the token or signature material to Flutter or H5

### Requirement: Sponsorship Idempotency
The system SHALL process repeated Afdian Webhooks and repeated active queries idempotently.

#### Scenario: Duplicate Webhook arrives
- **WHEN** Afdian sends the same successful order Webhook more than once
- **THEN** the system stores at most one effective sponsorship event for the idempotency key
- **AND** grants entitlement only once

#### Scenario: Webhook races with active query
- **WHEN** Webhook processing, user sync, and admin query confirm the same order concurrently
- **THEN** the order row or sponsor binding row is locked and the order transition, sponsorship event write, provider order number write, and entitlement ledger write happen in a database transaction
- **AND** unique constraints or idempotency keys ensure only one purchase entitlement effect is applied

### Requirement: Provider Order Query Fallback
The system SHALL support active Afdian order query as a fallback when Webhooks are delayed, lost, unbound, or inconclusive.

#### Scenario: Pending sponsor intent is queried
- **WHEN** a user or authorized operator requests synchronization for an unresolved sponsor intent or Afdian order number
- **THEN** the server calls Afdian `query-order` using server-side credentials
- **AND** applies the same order number, plan, amount, remark sponsor code, provider, channel, and idempotency checks before changing order state

#### Scenario: Unauthorized query attempt
- **WHEN** a user attempts to synchronize a sponsor order that belongs to another user
- **THEN** the system rejects the request unless the caller has authorized admin privileges

### Requirement: Result Page Is Non-Authoritative
The system SHALL NOT use Afdian browser return pages, user screenshots, or client-side result pages as proof of sponsorship.

#### Scenario: User sees sponsorship result page
- **WHEN** H5 or Flutter displays a sponsorship result page after opening Afdian
- **THEN** the page queries the server for order or membership status
- **AND** does not grant or display membership as active unless the server order is already verified
