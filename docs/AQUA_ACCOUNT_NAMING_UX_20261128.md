# Aqua account naming UX — 2026-11-28

## Implemented
The existing Aqua intake now labels Account display name explicitly, uses Example: Aqua Evaluation, and seeds the draft only from a saved display_name. Provider account numbers/names are never editable nickname defaults. Copy distinguishes Match-Trader Token Name from the Chase-only nickname. A preview retains provider identity and masked native account suffix. Draft and saved names are separate; failed saves retain the draft. Successful responses must match the requested canonical UUID and alias. Existing Accounts naming remains available without reconnection.

BrokerAccountResponse uses explicit alias-first presentation in Accounts and Trader OS. Existing Broker Room surfaces already prefer aliases. Unified portfolio presentation receives its resolved name through the backend account_name projection. Provider original name and account number remain separate backend fields. No execution or credential changes.

## Reference comparison
Reviewed Downloads/brokers-room.html, batcave-workspace.html and batcave-replay.html. Their accepted broker surface keeps account selection, broker identity and context together. This change retains that structure and does not add a new room or external token-renaming operation.

## Confirmed production failure
Production revision 349d2c687283254f4205f3b4e1822c03de6e332d lacks the display-name OpenAPI route; read-only schema inspection found no display_name column. Approved backend candidate 6b28f024b76df3d9f560ab77145b5b3cfbeee8ac contains the additive migration and owner-scoped endpoint. The current save failure cannot be fixed by reconnecting or generating credentials.

Migration/deployment remains withheld: physical disk/WAL headroom is not verified. Render disk charts returned no data; pg_ls_waldir is denied to the application role. Logical database size is not physical free-space proof.

## Validation and limits
Canonical ChaseINGreen Release device build passed from the isolated staged source export. 378 focused Swift package tests passed, including alias draft defaults, precedence, duplicate nicknames, masked preview, length/control-character rejection. 42 backend alias/intake/calendar tests passed, including provider refresh/reload, separate-owner denial, duplicate Aqua aliases, identity/authority rejection, additive migration and unchanged provider freshness clock.

No live nickname mutation or physical app-restart acceptance was performed. Historical Journal/Calendar records can contain embedded account labels; complete alias propagation through those records is NOT established. Resolve them by verified canonical account identity, never by nickname or guessed native-account matching, before declaring complete end-to-end acceptance.

The earlier distribution IPA predates this UX change. App Store Connect already contains an older 1.0 (14), so it cannot be replaced with another upload of that build number. Kelvin's tester identity/access has not been confirmed. No claim of Kelvin availability or completed production naming is made.
