# Surveillance Provenance

This folder keeps dated build notes, review registers, and investigation
artifacts that should not define the durable surveillance contract.

Current standing: the source metric extraction rule is accepted, rebuilt, and
validated. The HF alert signal is accepted for program triage and dashboard
review. EPI/status tables are candidate evidence objects under review and must
be promoted, refactored, renamed, or retired before any parallel status surface
is added. Older build notes in this folder that describe BI or EPI next steps
are historical context unless the current contracts say they still apply.

The stable contracts are documented in:

- [../contracts/README.md](../contracts/README.md)

Current user-facing dashboard guides:

- [malaria_dashboard_v2_management_note_2026-07-07.md](malaria_dashboard_v2_management_note_2026-07-07.md)
- [malaria_dashboard_v2_management_note_ar_2026-07-07.md](malaria_dashboard_v2_management_note_ar_2026-07-07.md)
- [malaria_dashboard_v2_glossary_en.md](malaria_dashboard_v2_glossary_en.md)
- [malaria_dashboard_v2_glossary_ar.md](malaria_dashboard_v2_glossary_ar.md)

Current Superset migration records:

- [surveillance_alerts_dashboard_v2_live_migration_2026-07-07.md](surveillance_alerts_dashboard_v2_live_migration_2026-07-07.md)
- [surveillance_alerts_dashboard_v2_cache_performance_2026-07-07.md](surveillance_alerts_dashboard_v2_cache_performance_2026-07-07.md)
- [surveillance_alerts_dashboard_v2_action_triage_refinement_2026-07-07.md](surveillance_alerts_dashboard_v2_action_triage_refinement_2026-07-07.md)

Current denominator decision records:

- [population_denominator_range_expansion_2026-07-07.md](population_denominator_range_expansion_2026-07-07.md)

If historical wording in this folder conflicts with the current contracts, use
the contracts. In particular, the current contract is HF-period cases plus
catchment/PPC-aware denominator allocation, not direct case assignment to
catchments.
