# itn024: household metrics, starting from the questions (2026-12-15)

Roadmap W2. Which questions about households matter, what past campaigns say about each, and what to measure. Evidence:
Dec 2024 replayed on its own configuration (410,572 households, 8,381 removed by its review, own lists for 134,463
households in finished villages), and the 2026 baseline. Counts only. Built on 2026-12-17: see the last section.

## The questions, in order of what they are worth

### 1. Who on the list has no record, in villages reported done?

Nothing shows this today. The measure in use, households recorded against listed, reads 105% for Dec 2024's finished
villages and hides it, because new households fill the place of the missing ones.

| Dec 2024, finished villages with a list | Households |
| --- | --- |
| Listed | 134,463 |
| Served from the list | 98,091 (73%) |
| No record, but the same or nearly the same name was recorded there | 4,387 |
| **No record and no similar name** | **31,985 (24%)**, the most that can have been missed |
| **Recorded households fewer than listed** | **15,050 (11%)**, the least, in 1,729 of 5,112 villages |

The truth lies between the last two: some were entered as new under another name, moved away, or were on the list by
mistake. It is concentrated: among villages listing 20 or more, 800 of 2,098 hold 82% of the households without a
trace. So it is a list of villages to call, then of names to ask about.

### 2. Did each household get the right number of nets?

The answer depends on a rule that is not settled for odd sizes of five and more (Q4).

- **Our check rounds down** (5 people, 2 nets), as the 2026 target list does per household ([itn002](itn002_planning_documents_vs_datarun_2026-11-19.md)).
- **The 2026 plan fits rounding up.** On the 324,859 households of the 2026 baseline, rounding up gives 0.5224 nets per
  person and rounding down 0.4866. The plan has 0.5221. The difference is about 99,000 nets.
- **Past teams did both:** up for 82% of such households in Dec 2024 and 4% in Mar 2024.

So the check raised 31% of Dec 2024's households for following another rule. Nets above and below the rule, counted in
nets, say more than flagged households, and add up at every level.

### 3. Was a household recorded twice, or made up?

The share of flagged rows the review removed separates the checks. The base rate is 2%.

| Check | Flagged rows | Removed |
| --- | --- | --- |
| Zero people or nets | 111 | 86% |
| Nonsense name | 3,924 | 54% |
| Same team, card and name in another village | 1,872 | 50% |
| Same card and name | 4,990 | 49% |
| Same name, people and nets | 5,701 | 47% |
| Same name | 7,372 | 38% |
| Name reused by the team | 600 | 37% |
| Same card | 17,683 | 29%, and 61% of all removals |
| Very large; identical numbers | 6,963 | 4 to 5% |
| Nets off the rule; father and son; one person; high under-5 or pregnant share; no or all female; new but listed | 0.1 to 31% of rows each | about 2%, the base rate |

Half of a true duplicate pair is kept, so 50% is close to perfect. The last line says nothing about a single household.

### 4. Who was reached?

People by group: under five (12.8% in Dec 2024), pregnant (2.3%), displaced (0.5%), male and female. Sums at every level.

### 5. Do the numbers look real?

The checks of the last line above describe an area or a team, not a household: rates to compare, never a list to call.

## What to measure, and how it adds up

| Measure | One value per | Adds up by |
| --- | --- | --- |
| Listed, served from the list, listed without a record, new | listed household; recorded household | sum |
| Households fewer than listed | village | sum of villages |
| Nets above the rule, nets below it | household | sum of nets |
| Households to check, with the reason | household, from the strong checks only | count |
| People by group | household | sum |
| Plausibility rates | household | flagged ÷ households, compared within a district |

**Shown as:** figures at every level down to the village; at household level two lists, "on the list without a record"
and "recorded, to check".

## Data sources this needs

1. **New:** `itn_list_entry`, one row per listed household of the campaign's villages: served or not, by which record,
   and a similar new name in the village if there is one.
2. **Added to `itn_locality_progress`:** served from the list, listed without a record, households fewer than listed.
3. **Added to `itn_household_fact`:** nets by the rule, nets above and below it, and one "to check" mark with its reason.

## Limits

- Dec 2024's lists were not reviewed as the 2026 ones were, so 2026's share without a record should be lower.
- The review removed mostly duplicates and false names. Father and son splits are a 2026 rule it did not apply, so its
  removals say nothing about them.

## Built (2026-12-17)

The three data sources above, with the nets rule rounded up (owner, 2026-12-17). Measured as built:

| Dec 2024 | Value |
| --- | --- |
| Listed households without record, in villages reported done | 31,939, in 3,479 villages |
| Households fewer than listed, in villages reported done | 14,982 |
| Households to check | 23,810 (5.8% of rows), holding 83% of the rows the review removed; 29% of them were removed |
| Households off the nets rule, rounded up | 8.4% (31% when rounded down); 5,353 nets above it, 33,250 below |

Villages count as done here only when every share reports DONE, which is why the first figure differs slightly from
the evidence above. On the review copy the households are matched to the list by name, so few are without record
(1,673) by construction. The rehearsal has 56 cases and 180 expectations, all met.

