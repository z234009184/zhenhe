## ADDED Requirements

### Requirement: Default Refresh-Based Supabase State
The system SHALL avoid creating long-lived Supabase Realtime subscriptions during normal app startup for state that can be refreshed.

#### Scenario: App starts with a logged-in user
- **WHEN** the app initializes services
- **THEN** it SHALL refresh VIP and resource state using ordinary Supabase queries
- **AND** it SHALL NOT subscribe to `profiles.stream()` for VIP state
- **AND** it SHALL NOT subscribe to `user_sessions` change events by default

### Requirement: VIP State Refresh
The system SHALL update VIP state through explicit refresh triggers with request throttling.

#### Scenario: User opens a VIP-gated feature
- **WHEN** the user attempts to use a VIP-only feature
- **THEN** the app SHALL refresh VIP status if the cached status is stale
- **AND** it SHALL allow access only when `vipStatus` is true and `vipExpireAt` is in the future

#### Scenario: App returns to foreground
- **WHEN** the app resumes from background
- **THEN** it SHALL refresh VIP status if the last refresh is older than the configured freshness window

### Requirement: Device Session Refresh
The system SHALL detect removed device sessions through ordinary queries instead of Realtime delete events.

#### Scenario: Current device session was removed remotely
- **WHEN** the app checks the current `device_id`
- **AND** no matching row exists in `user_sessions`
- **THEN** the app SHALL notify the user
- **AND** it SHALL sign out the current session

### Requirement: Non-Realtime User List
The system SHALL not use Supabase Presence for the online users screen by default.

#### Scenario: User opens the user list
- **WHEN** the user navigates to the user list screen
- **THEN** the app SHALL load the list using ordinary Supabase queries or a documented fallback
- **AND** it SHALL provide a manual refresh action

### Requirement: Short-Lived QR Login Realtime
The system SHALL limit any Supabase Realtime Broadcast usage for QR login to a short-lived interaction.

#### Scenario: QR login is active
- **WHEN** a QR login session starts
- **THEN** the app MAY create a Broadcast channel scoped to that token
- **AND** it SHALL release the channel when login succeeds, expires, errors, or the screen is closed

#### Scenario: QR login Realtime subscription fails
- **WHEN** the Broadcast channel times out or reports an error
- **THEN** the app SHALL show a recoverable error state
- **AND** it SHALL NOT throw an unhandled exception
