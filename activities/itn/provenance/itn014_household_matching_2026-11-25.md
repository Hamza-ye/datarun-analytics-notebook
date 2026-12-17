# itn014: household matching, its measured precision, and the duplicate-pair score (2026-11-25)

The owner asked how precise the household checks are, and whether the matching strategy is a strong one; then gave
the go for four upgrades. This checkpoint holds the measurements. The rules are stated once, in the
[contract](../ITN_OPERATIONAL_ANALYTICS_CONTRACT.md) (Household candidate checks); the calibrated values live in
[inputs/itn_parameter.csv](../inputs/itn_parameter.csv) (`dup_*`).

## How precision was measured

The test beds are the reviewed past records, replayed through the same build:
- Dec 2024 on its own configuration, with real list picks ([itn013](itn013_dec2024_replay_validation_2026-11-25.md));
- Mar 2024, Dec 2023 and 2021-22 on the 2026 route ([itn012](itn012_past_campaign_replay_2026-11-25.md)).

When a check catches a household recorded twice, the review removed one copy and kept the other. So a perfectly
precise duplicate check shows about half its flagged rows removed, and twice the removed share approximates the
precision on flagged pairs. The estimate has limits in both directions:
- reviewers missed some duplicates, which makes real precision higher;
- groups larger than pairs, and rows removed for other reasons, pull the other way.

## The first strategy, measured on Dec 2024

The first strategy was exact matching after a basic normalisation, within one village.

| Check | Rows removed among flagged | Approximate pair precision |
| --- | --- | --- |
| Same card and same name (tier 1) | 49%, 44%, 50% by phase | 88–100% |
| Same 4-part name with the same people and nets | 2,420 of 5,167 (47%) | about 94% |
| Same name, other people or nets | 139 of 1,603 (9%) | about 18% |
| Same card, different names (tier 2) | 22%, 31%, 25% by phase | 45–60%; mostly mistyped card numbers ([itn005](itn005_dec2024_validation_2026-11-21.md)) |
| New name already on the list (real picks) | 5% (phase 2), 2% (phase 3) | low |
| Name reused by one team across villages | 45 of 380 (12%), on the 2026 route replay | low |

The same name with the same people and nets was strong but hidden inside the plain same-name check. It is now its
own flag (`flag_name_and_counts`).

## Normalisation

The added steps cover hamza seats, the standalone hamza, Persian-keyboard letters, invisible marks, Arabic-Indic
digits, punctuation, the particles بن, ابن and بنت, and compound names (عبد, ابو). On Dec 2024 they change 30,505
names (7.4%), but put only 197 more rows (+2.7%) into same-name groups. 84 of those (43%) were rows the review
removed, so the additions are mostly real duplicates.

## Tools

`fuzzystrmatch` and `pg_trgm` were installed in schema `extensions`
([install script](../operations/install_matching_extensions.sql)). The database's character type is C, under which
pg_trgm treats Arabic letters as separators: the similarity of two Arabic names that differ by one letter is 0,
against 0.6 for a Latin pair. `levenshtein` counts characters correctly (one changed letter in 13 gives 1), so the
pairs use edit distance.

## Candidate pairs

Pairs are compared within a village, and only inside blocks: the same card, the same list entry, or names within
two letters that share their first or last part, with lengths within two characters. On Dec 2024 the name blocks hold
about 1.3 million pairs before the distance cut. The resulting 23,963 candidate pairs:

| Name | Card equal | Card different |
| --- | --- | --- |
| exact | 2,557 | 1,238 |
| one letter apart | 227 | 4,541 |
| two letters apart | 146 | 8,126 |
| different | 7,128 | |

How many removed rows sit in a candidate pair at all, the most any threshold can catch: 5,559 of 8,381 on Dec 2024
(66%), and 946 of 1,332 on the other campaigns (71%). The rest were removed for other reasons, or are duplicates
outside every block.

## The score

**Labels.** A pair counts as one household recorded twice when the review removed exactly one of its rows, and as
two households when it removed neither. Pairs with both rows removed are left out. Labelled pairs: Dec 2024, 5,750
duplicates and 17,572 others; the other campaigns, 856 and 13,556.

**Weights** (Fellegi–Sunter, fit on both replays), log2 of how much likelier each agreement is among duplicates:

| Agreement | Weight | Reading |
| --- | --- | --- |
| Name exact / one letter / two letters / different | +2.75 / −2.39 / −3.09 / +1.40 | Names a letter or two apart are usually relatives: brothers' names often differ by one letter (محمد, احمد). "Different" comes only from the card and entry blocks. |
| Card equal / different / missing | +2.47 / −2.77 / −1.67 | |
| People equal / different | +2.74 / −2.69 | |
| Nets equal / different | +1.97 / −2.60 | |
| Same team / other team | 0.00 / −3.19 | A household recorded twice is almost always recorded by one team. |
| Same workday / other day | −0.04 / +0.64 | |
| Same visit / other visit | −1.42 / +3.27 | Duplicates come mostly from a second visit or a re-sent report. |
| Same list entry / other | +2.24 / 0.00 | |

**Cross-test.** Weights and thresholds fit on one replay, measured on the other:

| Fit on | Tested on | Likely: precision, recall | Possible: precision, recall |
| --- | --- | --- | --- |
| Dec 2024 | Mar 2024, Dec 2023, 2021-22 | 87%, 74% | 27%, 94% |
| Mar 2024, Dec 2023, 2021-22 | Dec 2024 | 94%, 53% | 54%, 96% |

**Thresholds** (fit on both replays, the lowest scores reaching 90% and 50% precision):

| Band | Pooled pairs | Precision | Recall |
| --- | --- | --- | --- |
| Likely: score ≥ 7.24 | 4,937 | 94% | 70% |
| Possible or likely: score ≥ −2.8 | 11,426 | 54% | 93% |

**Limits.**
- The labels are a proxy.
- The model treats agreements as independent.
- Recall is counted among candidate pairs only.
- The 2026-route replay matches households to the list by name, while 2026 teams pick from the list, so its pair mix
  can differ from the field's.
- Recalibrate after phase 1 of 2026, on its own review.
