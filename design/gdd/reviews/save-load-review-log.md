# save-load.md — Review Log

## Review — 2026-05-16 — Verdict: APPROVED
Scope signal: L
Specialists: (lean mode — no specialist agents spawned)
Blocking items: 0 | Recommended: 3 (all NTH)
Summary: 8/8 sections complete; 10 Rules + 7 Formulas + 11 Edge clusters + 7-state machine + 14 AC clusters (~117 BLOCKING / ~9 NTH); D1-D8 decisions fully locked into Rules + ACs + test entries; bidirectional dependency declarations verified against letter-data / time-calendar / scene-management (all three upstream GDDs already list save-load as downstream). Three non-blocking polish items: (1) F6 `_seqNN` format may overflow at n=100 — clarify break/widen-to-%03d, (2) `reload_resources()` listed in both public-API (Rule 1) and dev-only (Rule 8.3) — clarify release-build presence, (3) self-reported AC count (~95) understates actual count (~117). No new ADR required for MVP; Q-MIG-1 / Q-CLOUD-1 / Q-RL-1 / Q-UX-1 / Q-RECOVER-1 already tracked as Open Questions with owners + deadlines.
Prior verdict resolved: First review

## Review — 2026-05-16 (2nd pass) — Verdict: APPROVED with cleanup recommended

Scope signal: L (sustained)
Specialists: 仅主会话 (lean mode)
Blocking items: 0 | Recommended: 1（含 2 处 stale-ref 子项） | NTH: 2（沿用首次复核未处理项）
Prior verdict resolved: Partial — cross-review v2 W-3 主锚 (Rule 3.2 表格删 step 2 + L267 显式锚点 + 旧称 § L.4 → § Save / Load Serialization 3 处改名) 已干净落地；但 2 处下游残留 stale-refs 未清扫。

### W-3 修订落地验证（spot-check）

✅ **L262-266 Rule 3.2 priority 表格**：step 1=HIGHEST=0 letter-data / step 2=NORMAL=100 其他子系统 / step 3=NORMAL=100 UI / step 4=LOWEST=999 SaveSystem。scene-manager 已从表中删除。
✅ **L267 显式锚点**：W-3 修订说明完整，引用 scene-management Rule 4 / Rule 5 自治。
✅ **letter-data § Save / Load Serialization 锚点改名**：grep 全文确认 3 处旧 § L.4 引用均已迁移（L1171 typed sub-Resource schema 表 / 等）。

### 2 处 stale-refs 未清扫（Recommended，非阻塞）

1. **L307**："letter-data / scene-management：当前 GDD 已在 HIGHEST=0 / NORMAL=100，符合契约" —— W-3 后 scene-management 不挂 priority bus，应改写为 "letter-data：HIGHEST=0；scene-management 走自身 state machine 不挂 priority bus（见 Rule 3.2 W-3 锚）"。
2. **L888**：Rule 9.5 residual pipeline example 第 3 行 `↓ HIGHEST=0  scene-manager 快照` —— 与 Rule 3.2 表格直接矛盾。Letter Delivery / Inner Monologue 等未来下游作者会按 example 实施，引入 W-3 想消除的 priority bus 错挂。应删除该行或改注 "scene-manager 走自身 state machine，不挂 priority bus"。

### NTH（沿用首次复核未处理）

- F6 `_seqNN` 格式 n=100 溢出策略未定；建议 break 或 widen 到 `%03d`
- `reload_resources()` 同时挂 Rule 1 public-API 与 Rule 8.3 dev-only —— release-build 存在性需澄清
- 首次复核 AC 计数（self-reported ~95 / 实际 ~117）未对齐

### 后续

建议下次 mini-edit 一并扫 L307 + L888（3 分钟修订），完整收尾 W-3。systems-index 保持 Approved。

### 后记 — 2026-05-16 W-3 清扫完成

L307 已重写（letter-data HIGHEST=0 / scene-management 不挂 priority bus）；L888 整行删除（example pipeline 现与 Rule 3.2 表格一致）。W-3 修订簇闭环。**Verdict 升回 APPROVED（cleanup 已完成）**。NTH 3 项沿用未处理（F6 _seqNN n=100 / reload_resources() 双归属 / AC 计数偏差）。

