# Task 12 Unresolved TFC CHV Target Probe

Date: 2026-07-02

Probe script:

- [../31_profile_iccm_unresolved_tfc_chv_targets.sql](/home/hamza/datarun_analytics/scripts/iccm/31_profile_iccm_unresolved_tfc_chv_targets.sql)

## Purpose

Inspect the 19 rows in `iccm_work.iccm_tfc_chv_authority_input` where current
TFC assignment target evidence exists, but the target CHV org unit does not
bridge to an enabled current CHV `public.team` by the MVP normalized-code rule.

This is evidence only. It does not create manual bridges, patch CHV registry
identity, or remove rows from the TFC target surface.

## Result Summary

The unresolved rows are not caused by missing TFC permissions.

- All 19 rows are non-deleted TFC assignments for
  `chvs_monthly_reports_tfc`.
- All 19 assignment rows include `["uTociSCWOiK"]`.
- All 9 related TFC teams are enabled.
- All 9 related TFC teams have one activated user.
- All 9 related TFC teams have `form_permissions` with
  `uTociSCWOiK` and `ADD_SUBMISSIONS`.
- None of the 19 unresolved TFC assignment UIDs has a current
  `public.data_submission` row.
- None of the 19 unresolved TFC assignment UIDs has a current `public.events`
  row.

The unresolved rows are caused by target org units without matching current CHV
team-position identities.

- No unresolved target has a `public.team` candidate by normalized code.
- No unresolved target has a `public.team` candidate by raw leading-`9` org-unit
  code.
- No unresolved target has a `public.team` candidate by exact target org-unit
  name.
- No unresolved target has a same-code `public.org_unit` without the leading
  `9`.

## Code-Level Evidence

| CHV code | target OU code | target name | district | TFC team | legacy monthly | current team candidate | active submissions touching target |
| --- | --- | --- | --- | --- | ---: | --- | --- |
| `171927` | `9171927` | ارسام محمد عبدالله أبو هيجه | `1719` Sharas | `9171900` | 6 rows, 2025-05 to 2025-10 | none | 2 supply target submissions |
| `172486` | `9172486` | نجلاء صالح يحي سعدان | `1724` Bani Qa'is | `9172400` | 0 | none | 0 |
| `172487` | `9172487` | عائشه حسن محمد قادري | `1724` Bani Qa'is | `9172400` | 0 | none | 0 |
| `173105` | `9173105` | امل عسكر هادي علي الأشرم | `1731` Qarah | `9173100` | 0 | none | 0 |
| `173106` | `9173106` | إيناس حسن مشعل قاسم | `1731` Qarah | `9173100` | 0 | none | 0 |
| `180955` | `9180955` | امنة إبراهيم محمد شوعي عقار | `1809` Ad Dahi | `9180900` | 0 | none | 0 |
| `181132` | `9181132` | سميرة يحيى عبدالله أحمد الشريف | `1811` Al Hajjaylah | `9181100` | 0 | none | 0 |
| `181133` | `9181133` | مريم عزي شوقي علي | `1811` Al Hajjaylah | `9181100` | 0 | none | 0 |
| `181532` | `9181532` | اميرة أحمد يحيى عبدالله سالم | `1815` As Sukhnah | `9181500` | 0 | none | 0 |
| `270767` | `9270767` | نادية أحمد شوقي جابر | `2707` Bani Sa'd | `9270700` | 0 | none | 0 |
| `290838` | `9290838` | ملوك محمد زيد صلاح زقلان | `2908` Habur Zulaymah | `9290800` | 0 | none | 0 |
| `290839` | `9290839` | سحر أحمد محسن أحمد العمري | `2908` Habur Zulaymah | `9290800` | 0 | none | 0 |
| `290841` | `9290841` | سيناء محمد علي عبدالله الزاقري | `2908` Habur Zulaymah | `9290800` | 0 | none | 0 |
| `290842` | `9290842` | سحر هادي محسن مهيوب | `2908` Habur Zulaymah | `9290800` | 0 | none | 0 |
| `290843` | `9290843` | أسارة محمد حميد زقلان | `2908` Habur Zulaymah | `9290800` | 0 | none | 0 |
| `290844` | `9290844` | فوزية أحمد يحيى زقلان | `2908` Habur Zulaymah | `9290800` | 0 | none | 0 |
| `290845` | `9290845` | رباب يحيى ناصر زقلان | `2908` Habur Zulaymah | `9290800` | 0 | none | 0 |
| `290846` | `9290846` | شنون خالد صالح جعفر الزاقري | `2908` Habur Zulaymah | `9290800` | 0 | none | 0 |
| `310444` | `9310444` | فاطمة أحمد محمد محمد عبدالله | `3104` Mazhar | `9310400` | 0 | none | 0 |

## Org-Unit Position

- All 19 unresolved targets exist as `public.org_unit` rows using the leading
  `9` code form.
- All 19 have a district parent at level 3.
- `171927` / `9171927` has `org_unit.level = 4`.
- The other 18 target org units currently have `org_unit.level IS NULL`, but
  their parent chain still reaches district and governorate.
- The 18 non-legacy target org units were created on 2026-02-17 and last
  modified on 2026-02-19 or 2026-02-20.

## Submission Evidence

Only `171927` has current submissions touching the unresolved target org unit,
and those are supply submissions where the CHV org unit is the target:

| submission | activity | template | actor team | target org unit | assignment |
| --- | --- | --- | --- | --- | --- |
| `pqiwMMYIsqb` | `amdd202601` | `hf_receipt_902` | `1703034` | `9171927` | `wFCkeetQWdQ` |
| `V0Xwqf45mjZ` | `amdd202601` | `wh_stocktake_901` | `1703034` | `9171927` | `wFCkeetQWdQ` |

There are no `public.data_submission` rows where any of the 19 unresolved CHV
codes appears as the submitting actor team code.

## Interpretation

For this MVP, the safest classification is:

- Keep all 19 rows in `iccm_tfc_chv_authority_input` as
  `unresolved_no_chv_team_code_match`.
- Do not infer current CHV actor identity from TFC target org units alone.
- Treat `171927` as stronger domain identity evidence because it exists in
  legacy monthly CHV history and as a supply target, but still not as a current
  CHV team-position until an authority declares the bridge.
- Treat the other 18 as target-org-unit-only evidence until a current CHV team,
  legacy/admin row, or manual authority confirms their durable CHV identity.

## Questions for Hamza

1. Is `171927` an existing CHV whose current CHV team-position is missing, or
   should it stay target-only until a current actor identity exists?
2. Are the 18 no-legacy/no-team targets planned/new CHVs that should become
   durable CHV identities, or should they remain TFC target-only evidence for
   now?
3. Should unresolved TFC target rows remain in the responsibility surface, but
   be blocked from CHV observed-work joins until a bridge is declared?
