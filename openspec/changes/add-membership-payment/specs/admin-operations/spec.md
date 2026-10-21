## ADDED Requirements

### Requirement: Minimal Sponsorship Visibility
The system SHALL provide authorized minimal views for users, sponsor bindings, sponsorship orders, sponsorship events, entitlement snapshots, and entitlement ledger entries.

#### Scenario: Operator investigates an order
- **WHEN** an authorized operator searches by user, sponsor code, Afdian order number, or sponsorship status
- **THEN** the system returns enough binding, order, Webhook, query, and entitlement context to determine the current state

### Requirement: Manual Query Compensation
The system SHALL allow authorized operators to trigger Afdian `query-order` for unresolved pending, unbound, or anomalous sponsorship orders.

#### Scenario: Operator syncs pending order
- **WHEN** an authorized operator triggers active Afdian query for a pending sponsorship order
- **THEN** the system queries Afdian by provider order number when available, or uses the stored sponsor binding context for reconciliation
- **AND** applies the same sponsorship verification and idempotent entitlement logic as Webhook processing

#### Scenario: Unauthorized sync attempt
- **WHEN** a non-admin attempts to trigger manual query compensation for another user's sponsorship order
- **THEN** the system rejects the request and does not change entitlement records

### Requirement: Anomalous Sponsorship Review
The system SHALL surface anomalous sponsorship states for manual review.

#### Scenario: Sponsorship event is anomalous
- **WHEN** the system detects invalid token, missing remark, unknown sponsor code, expired sponsor code, amount mismatch, plan mismatch, repeated inconsistent Webhooks, query failure, or entitlement grant failure
- **THEN** the order appears in an anomaly list with reason and recommended next action

### Requirement: Manual Binding Resolution
The system SHALL support minimal authorized resolution for Afdian orders that cannot be automatically mapped to a Danbo user.

#### Scenario: User forgot sponsor code
- **WHEN** a paid Afdian order is verified but lacks a usable sponsor code
- **THEN** an authorized operator can review external evidence and, if valid, bind the order to a Danbo user once
- **AND** the entitlement grant still uses the same ledger idempotency rules

### Requirement: Refunds Deferred
The system SHALL defer complex refund automation from the first release.

#### Scenario: Refund is requested in first release
- **WHEN** a user requests a refund during the first release
- **THEN** the request is handled outside the automated sponsorship flow according to manual support policy
- **AND** no automatic refund or entitlement revocation workflow is required in this change
