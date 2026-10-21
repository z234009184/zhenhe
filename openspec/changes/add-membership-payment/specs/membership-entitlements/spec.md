## ADDED Requirements

### Requirement: Server Authoritative Entitlements
The system SHALL treat server-side entitlement records as the only authoritative source for membership status.

#### Scenario: App refreshes membership status
- **WHEN** an authenticated user opens the app or logs in
- **THEN** the app fetches the user's entitlement snapshot from the server
- **AND** the app displays membership status from that server response

#### Scenario: Local membership state is tampered
- **WHEN** local storage or reactive client state indicates membership without a matching server entitlement
- **THEN** protected membership features remain unavailable after the next server refresh

### Requirement: Entitlement Ledger
The system SHALL record every entitlement grant, extension, legacy CDK bridge, and minimal manual grant in an append-only entitlement ledger.

#### Scenario: Sponsorship grants entitlement
- **WHEN** a verified paid Afdian sponsorship order is processed for the first time
- **THEN** the system writes an entitlement ledger entry linked to the sponsorship order
- **AND** updates the current entitlement snapshot idempotently

#### Scenario: Duplicate grant attempt
- **WHEN** the same paid sponsorship order is processed again
- **THEN** the system does not create duplicate entitlement duration or duplicate ledger effects

#### Scenario: Early renewal extends membership
- **WHEN** an already-active member sponsors another non-recurring membership period
- **THEN** the new period is added from `max(current_active_until, verified_paid_at)` rather than shortening the existing membership

### Requirement: Legacy CDK Compatibility
The system SHALL preserve existing CDK-based entitlement behavior while introducing membership entitlements.

#### Scenario: Legacy CDK user has no sponsored membership
- **WHEN** a user has valid legacy CDK status but no new membership entitlement
- **THEN** the unified entitlement service reports the user as eligible for legacy-gated capabilities

#### Scenario: Sponsored member also has legacy CDK
- **WHEN** a user has both legacy CDK status and a sponsored membership entitlement
- **THEN** the unified entitlement service returns the highest effective entitlement without losing either source's auditability

### Requirement: Membership Copy Compliance
The system SHALL describe membership as software service, sponsorship, or premium functionality rather than paid access to copyrighted影视内容或片源.

#### Scenario: Product name is shown
- **WHEN** a membership plan is displayed in Flutter, H5, backend metadata, or Afdian sponsorship descriptions
- **THEN** the wording avoids claims such as paid影视资源、VIP片源、解锁片源 or similar high-risk descriptions

### Requirement: Store Policy Compliance
The system SHALL only offer external sponsorship flows in distribution channels where that path is allowed by the platform policy.

#### Scenario: Store-distributed build enables sponsorship entry
- **WHEN** a build is distributed through iOS App Store, Google Play, or another store with digital payment rules
- **THEN** the sponsorship entry follows that store's IAP, external payment, or creator-support policy before exposing the Afdian sponsorship path
