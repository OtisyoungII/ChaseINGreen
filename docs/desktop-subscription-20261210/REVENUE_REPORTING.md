# Revenue reporting client correction — December 10, 2026

Preserves f65d415 runtime functionality. Admin now consumes additive backend membership_reporting classifications for cards, filters, table membership and subscription evidence. Gold members exclude administrators; production/Sandbox subscriber classifications remain independent from access grants. Complimentary and expired records have distinct filters/counts. Unverified is not falsely labeled Free. Existing legacy responses remain decodable, but unavailable classification is explicit. Counts describe loaded accounts, not the entire customer population. Sales/proceeds are unavailable, never inferred from Gold counts.

12 focused Admin presentation/contract tests passed. Native macOS and generic iOS Debug builds succeeded with the existing Xcode project and scheme. No upload, installation or new physical acceptance. No held release or AWS candidate modifications.

Backend reporting fields are not deployed. Approval is required before deploying/installing this coordinated pair. See backend REVENUE_CORRECTIONS.md for notification integration, migration and acceptance gates. Customer entitlement authority and StoreKit purchasing were not changed in this Apple correction.
