# Decision Gate Register

Date started: 2026-07-03

Status: non-contract register.

This file records open gated decisions that should not block current candidate work
but should be triggered before a later durable surface is settled.

Use this register when an item is:

- important enough that it should not live only in chat;
- not settled enough to patch a contract;
- likely to be triggered by later product, projection, BI, or domain work.

Do not use this file as a progress log. Keep each gate short, link to the
evidence note, and close or replace the gate when the decision is settled.

## Gates

| gate key | status | scope | gated default | trigger | close condition | evidence |
| --- | --- | --- | --- | --- | --- | --- |
| `case_stock_overlap_reference_slice_boundary` | `provisional_open` | HF/CHV case-stock overlap identity and scope readiness | Treat case-stock overlap as a future reference slice for shared identities, source-system bridges, and in-scope membership only. Do not calculate consumption, reconciliation, period alignment, correlation, or BI metrics in `ref_core`. | Before starting management-facing case-stock correlation, RDT-consumption comparison, anti-malarial-consumption comparison, or external case-source integration work. | Profile and settle the minimal HF/CHV identity, bridge, and source-scope readiness contract, or deliberately move the work to a downstream contract with reviewed inputs. | [REFERENCE_PATTERN_COMPARISON_2026-07-02.md](/home/hamza/datarun_analytics/scripts/upstream/REFERENCE_PATTERN_COMPARISON_2026-07-02.md) |
