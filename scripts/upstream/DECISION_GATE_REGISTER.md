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
| `case_stock_overlap_reference_slice_boundary` | `closed_downstream_2026_07_14` | HF malaria service/stock overlap identity and scope readiness | Keep calculations out of `ref_core`; join accepted downstream stock intervals to accepted surveillance facts by exact canonical HF code and retain unmatched rows. | Closed for the implemented HF comparison. Reopen only for CHV scope, alternative-code promotion, or another source population. | The downstream [alignment contract](/home/hamza/datarun_analytics/scripts/supply/stock_domain/contracts/HF_MALARIA_SERVICE_ALIGNMENT_CONTRACT.md) profiles and fixes identity, exact interval alignment, comparison families, strict eligibility, diagnostic issue impact, and BI scope without changing either domain. | [REFERENCE_PATTERN_COMPARISON_2026-07-02.md](/home/hamza/datarun_analytics/scripts/upstream/REFERENCE_PATTERN_COMPARISON_2026-07-02.md) |
| `amdd_stocktake_unit_confirmation` | `provisional_open` | AMDD `wh_stocktake_901` RDT/PMQ stocktake unit convention, including store-point snapshots and generic `PMQ` alias | Treat AMDD stocktake RDT/PMQ quantities as smallest-UOM counts with multiplier `1`; keep product rows `valid_with_warning`. Do not apply receipt pack multipliers to stocktake balances by default. | Before accepting AMDD inventory/reconciliation, or when inventory confirms store-point stocktake was counted in kit/pack/tape units. | Inventory confirms smallest-UOM convention for target-holder and store-point stocktake, or product bridge rows are patched to a confirmed holder/unit convention. | [AMDD_CAMPAIGN_SOURCE_AUTHORITY_WORKSHEET.md](/home/hamza/datarun_analytics/scripts/upstream/AMDD_CAMPAIGN_SOURCE_AUTHORITY_WORKSHEET.md) |
| `amdd_hf_movement_alias_unit_confirmation` | `provisional_open` | AMDD direct-HF `hf_receipt_902` / `hf_return_904` movement aliases `MRDT`, `DRDT`, `PMQ`, and `DRDT25` | Keep these rows visible as product issues until a lane-safe movement alias rule is accepted. Do not let store/team movement pack rules silently define direct-HF receipt/removal alias units. | Before accepting AMDD direct-HF product quantity or inventory outputs that consume those rows. | Confirm the aliases are smallest-UOM direct-HF movement values and add reviewed bridge rules, or correct upstream category values to accepted explicit options. | [AMDD_CAMPAIGN_SOURCE_AUTHORITY_WORKSHEET.md](/home/hamza/datarun_analytics/scripts/upstream/AMDD_CAMPAIGN_SOURCE_AUTHORITY_WORKSHEET.md) |
