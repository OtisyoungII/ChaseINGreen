# 18:54 EST failure — replacement installation

Owner failure remains OPEN; no new physical PASS or broker acceptance is asserted.

- Source repair: 0c3035cc950aadfc9252169bf399ac503b11f27b, pushed on repair/manual-management-ui-20261129.
- Canonical Debug scheme/destination: ChaseINGreen, Otis iPhone15Pro 00008130-000158A20109001C.
- Version 1.1 (15), com.APLDEVO.ChaseINGreen. In-place install and launch succeeded;
  no uninstall, data reset, credential change or Deon installation.
- Debug dylib SHA256: 105343fbe5a124bafeb02a85bfe538c1bd98854ed3c86ffd65c7cc1f4ae99889.
- Logs: /tmp/chase-1854-debug.log, /tmp/chase-1854-install.json, /tmp/chase-1854-launch.json.
- 10 focused Swift tests passed. Backend candidate 3181f5b6c33ae91e05648f5453904a305c251b40 has 148 focused tests passing; NOT deployed.
- Existing related, previously uncommitted editor session-refresh correction (7 additions/6 removals) is incorporated into the new bounded refresh implementation. Unrelated edits remain unstaged; the pre-existing ManualPositionManagement model content was checked byte-for-byte against /tmp/chase-1854-repair-baseline.
- Installed build contains preserved unrelated local work; this is not certification of that work.
- Production remains 73b677fc22c0f5e316f5f7285c4418d9d307dbc0. Gates unchanged/OFF. No live orders, amendments or closures.

Next owner test: choose an existing exact position and partial preset, Review Partial
Close → Continue to permission review. Confirm exact quantity/account/position and
visible permission control. STOP before granting permission or submitting an order.
Copy Trader and Auto Trader remain OFF. Separate activation and exact-operation
confirmation remain required before live broker acceptance.
