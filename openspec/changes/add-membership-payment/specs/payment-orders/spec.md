## ADDED Requirements

### Requirement: Server Created Sponsor Intents
The system SHALL create sponsorship intents on the server using server-owned plan pricing, duration, and Afdian plan mapping.

#### Scenario: User requests sponsorship intent
- **WHEN** an authenticated user selects a sponsorship membership plan
- **THEN** the server creates or reuses a sponsor binding using stored plan price, duration, and Afdian `plan_id`
- **AND** ignores any client-supplied amount or entitlement duration

#### Scenario: Invalid plan requested
- **WHEN** the requested plan is disabled, unknown, or not mapped to an Afdian plan
- **THEN** the server rejects the intent without creating a payable sponsorship path

#### Scenario: Amount is stored
- **WHEN** the server stores a sponsorship plan or order
- **THEN** the amount is stored as integer cents
- **AND** payment comparison does not rely on floating-point arithmetic

### Requirement: Afdian Sponsorship Provider Tracking
The system SHALL store Afdian sponsorship as the only payment provider and channel in the first release.

#### Scenario: Afdian sponsorship intent
- **WHEN** a sponsorship intent is created
- **THEN** the order or binding records provider `afdian` and channel `sponsorship`

#### Scenario: Unsupported provider requested
- **WHEN** the client requests any provider other than `afdian` or any channel other than `sponsorship`
- **THEN** the server rejects checkout because all non-Afdian sponsorship channels are out of current scope

### Requirement: Sponsor Code Binding
The system SHALL generate a Danbo sponsor code that maps Afdian order remarks to a Danbo user.

#### Scenario: Sponsor code is created
- **WHEN** an authenticated user requests a sponsorship intent and has no active sponsor code
- **THEN** the server generates a hard-to-guess `sponsor_code`
- **AND** stores it with the user id, status, expiration policy, provider, and channel
- **AND** returns the code, Afdian creator URL, and user-facing instruction to fill the code into the Afdian order remark

#### Scenario: Existing sponsor code is reused
- **WHEN** an authenticated user already has an active sponsor code
- **THEN** the server returns the existing code unless it is expired, revoked, or rotated by policy

#### Scenario: Client attempts to forge sponsor code
- **WHEN** Flutter or H5 submits a custom sponsor code for another user
- **THEN** the implementation rejects that pattern and requires server-side code creation

### Requirement: Sponsorship Order Status Tracking
The system SHALL maintain explicit sponsorship order states for pending, paid, fulfilled, failed, unbound, closed, and anomalous flows.

#### Scenario: Sponsorship is pending
- **WHEN** a sponsor intent exists but no verified Afdian Webhook or successful query exists
- **THEN** the order or binding remains pending and no entitlement is granted

#### Scenario: Sponsorship succeeds
- **WHEN** an Afdian order is verified as successful by Webhook plus trusted query, or by trusted query fallback
- **THEN** the order transitions to fulfilled and entitlement processing starts once

#### Scenario: Afdian order number is stored
- **WHEN** an Afdian sponsorship order is verified successfully
- **THEN** the order stores Afdian `out_trade_no` as provider trade number
- **AND** the same provider trade number cannot be associated with a different local user or order
