"""Duplicate-pair score calibration (roadmap B5), run by `itn.py calibrate-duplicates`: the weights and thresholds of
itn_household_pair's score from the reviewed past campaigns, and how precise and complete each threshold is.

Labelled pairs come from two replays of reviewed records: itn_dec2024 (Dec 2024 on its own configuration,
`validate-dec2024`) and itn_review built with `review-data --complete` (Mar 2024, Dec 2023 and 2021-22 on the 2026
route). A candidate pair counts as one household recorded twice when the review removed exactly one of its two rows,
and as two households when it removed neither; pairs whose rows were both removed are left out. Reviewers missed some
duplicates and removed rows for other reasons, so the labels, and the precision measured on them, are approximate.

Each feature level's weight is log2(m / u), m and u being its share among duplicate pairs and among the others, with
half-count smoothing: the Fellegi-Sunter weights. Weights fit on each replay are tested on the other, then fit on both
for use. The thresholds are the lowest scores whose precision on the pooled pairs reaches 90% (likely) and 50%
(possible). Writes them into inputs/itn_parameter.csv; `itn.py load-inputs` then puts them into itn_work.
"""
import csv
import io
import math
from collections import defaultdict
from datetime import date

import itn

REPLAYS = {'Dec 2024': ('itn_dec2024_src', 'itn_dec2024'),
           'Mar 2024, Dec 2023, 2021-22': ('itn_review_src', 'itn_review')}
FEATURES = ['name', 'card', 'people', 'nets', 'team', 'day', 'visit', 'entry']
PARAMETER = {  # (feature, level) -> itn_parameter name
    ('name', 'exact'): 'dup_w_name_exact', ('name', 'one edit'): 'dup_w_name_one_edit',
    ('name', 'two edits'): 'dup_w_name_two_edits', ('name', 'different'): 'dup_w_name_different',
    ('card', 'equal'): 'dup_w_card_equal', ('card', 'different'): 'dup_w_card_different',
    ('card', 'missing'): 'dup_w_card_missing',
    ('people', 't'): 'dup_w_people_equal', ('people', 'f'): 'dup_w_people_different',
    ('nets', 't'): 'dup_w_nets_equal', ('nets', 'f'): 'dup_w_nets_different',
    ('team', 't'): 'dup_w_team_same', ('team', 'f'): 'dup_w_team_different',
    ('day', 't'): 'dup_w_day_same', ('day', 'f'): 'dup_w_day_different',
    ('visit', 't'): 'dup_w_visit_same', ('visit', 'f'): 'dup_w_visit_different',
    ('entry', 't'): 'dup_w_entry_same', ('entry', 'f'): 'dup_w_entry_different',
}
LEVELS = defaultdict(list)
for (feature, level) in PARAMETER:
    LEVELS[feature].append(level)
LIKELY_PRECISION, POSSIBLE_PRECISION = 0.90, 0.50


def labelled(src, tgt):
    """Feature combinations of the replay's candidate pairs with their duplicate and other counts."""
    rows = []
    for line in itn.psql(f"""
SELECT p.name_level, p.card_level, p.people_equal, p.nets_equal, p.same_team, p.same_day, p.same_visit, p.same_entry,
       count(*) FILTER (WHERE (coalesce(ra.removed_by_review, '') = 'yes')
                              <> (coalesce(rb.removed_by_review, '') = 'yes')) AS duplicates,
       count(*) FILTER (WHERE coalesce(ra.removed_by_review, '') <> 'yes' AND coalesce(rb.removed_by_review, '') <> 'yes')
           AS others
FROM "{tgt}".itn_household_pair p
JOIN "{src}".replay_household ra ON ra.hid = p.household_row_id_a
JOIN "{src}".replay_household rb ON rb.hid = p.household_row_id_b
WHERE p.side = 'A'  -- each pair once
GROUP BY 1, 2, 3, 4, 5, 6, 7, 8;""", src, tgt, tuples=True, readonly=True).splitlines():
        f = line.split('\t')
        rows.append((dict(zip(FEATURES, f[:8])), int(f[8]), int(f[9])))
    return rows


def ceiling(src, tgt):
    """Removed rows, and how many of them sit in any candidate pair: the most any threshold can catch."""
    out = itn.psql(f"""
SELECT count(*) FILTER (WHERE r.removed_by_review = 'yes'),
       count(*) FILTER (WHERE r.removed_by_review = 'yes' AND EXISTS (
           SELECT 1 FROM "{tgt}".itn_household_pair p
           WHERE p.household_row_id_a = h.household_row_id OR p.household_row_id_b = h.household_row_id))
FROM "{tgt}".itn_household_fact h JOIN "{src}".replay_household r ON r.hid = h.household_row_id
WHERE NOT h.before_start;""", src, tgt, tuples=True, readonly=True).split('\t')
    return int(out[0]), int(out[1])


def fit(rows):
    """Fellegi-Sunter weights from labelled feature combinations."""
    dup_total = sum(d for _, d, _ in rows)
    other_total = sum(o for _, _, o in rows)
    weights = {}
    for feature, levels in LEVELS.items():
        for level in levels:
            d = sum(dc for f, dc, _ in rows if f[feature] == level)
            o = sum(oc for f, _, oc in rows if f[feature] == level)
            m = (d + 0.5) / (dup_total + 0.5 * len(levels))
            u = (o + 0.5) / (other_total + 0.5 * len(levels))
            weights[PARAMETER[(feature, level)]] = round(math.log2(m / u), 2)
    return weights


def score(features, weights):
    return round(sum(weights[PARAMETER[(f, features[f])]] for f in FEATURES), 2)


def curve(rows, weights):
    """(threshold, pairs at or above, duplicates among them, precision, recall), from the highest score down."""
    by_score = defaultdict(lambda: [0, 0])
    for f, d, o in rows:
        s = score(f, weights)
        by_score[s][0] += d
        by_score[s][1] += o
    dup_total = sum(d for _, d, _ in rows)
    out, dups, total = [], 0, 0
    for s in sorted(by_score, reverse=True):
        dups += by_score[s][0]
        total += by_score[s][0] + by_score[s][1]
        out.append((s, total, dups, dups / total if total else 0, dups / dup_total if dup_total else 0))
    return out


def threshold(points, precision):
    """The lowest score whose cumulative precision still reaches the target."""
    best = None
    for s, _, _, p, _ in points:
        if p >= precision:
            best = s
    return best


def at(points, t):
    """Pairs, duplicates, precision and recall at a threshold."""
    chosen = [pt for pt in points if pt[0] >= t]
    return chosen[-1] if chosen else (t, 0, 0, 0, 0)


def calibrate(write=True):
    data = {name: labelled(src, tgt) for name, (src, tgt) in REPLAYS.items()}
    for name, rows in data.items():
        src, tgt = REPLAYS[name]
        removed, in_pairs = ceiling(src, tgt)
        print(f'{name}: {sum(d for _, d, _ in rows)} duplicate pairs, {sum(o for _, _, o in rows)} other pairs; '
              f'{in_pairs} of {removed} removed rows ({in_pairs / removed:.0%}) sit in a candidate pair')
    print('\nCross-test: weights and thresholds fit on one replay, measured on the other')
    names = list(data)
    for train, test in ((names[0], names[1]), (names[1], names[0])):
        w = fit(data[train])
        pts = curve(data[train], w)
        likely, possible = threshold(pts, LIKELY_PRECISION), threshold(pts, POSSIBLE_PRECISION)
        test_pts = curve(data[test], w)
        for label, t in (('likely', likely), ('possible', possible)):
            if t is None:
                print(f'  fit on {train}: no {label} threshold reaches its precision')
                continue
            _, pairs, dups, prec, rec = at(test_pts, t)
            print(f'  fit on {train}, {label} at {t}: on {test} {pairs} pairs, precision {prec:.0%}, recall {rec:.0%}')
    pooled = data[names[0]] + data[names[1]]
    weights = fit(pooled)
    pts = curve(pooled, weights)
    likely, possible = threshold(pts, LIKELY_PRECISION), threshold(pts, POSSIBLE_PRECISION)
    print('\nWeights fit on both replays (log2 of how much likelier among duplicates):')
    for (feature, level), name in PARAMETER.items():
        print(f'  {feature:7s} {level:10s} {weights[name]:+.2f}')
    print('\nPooled pairs by threshold (score, pairs at or above, duplicates, precision, recall):')
    for s, total, dups, p, r in pts[:: max(1, len(pts) // 25)]:
        print(f'  {s:+7.2f} {total:8d} {dups:7d} {p:6.0%} {r:6.0%}')
    for label, t in (('likely', likely), ('possible', possible)):
        _, pairs, dups, prec, rec = at(pts, t)
        print(f'{label}: score >= {t}: {pairs} pairs, precision {prec:.0%}, recall {rec:.0%}')
    if write and likely is not None and possible is not None:
        values = dict(weights, dup_score_likely=likely, dup_score_possible=possible)
        write_parameters(values)
    return weights, likely, possible


def write_parameters(values):
    path = itn.INPUTS / 'itn_parameter.csv'
    with open(path, newline='', encoding='utf-8-sig') as f:
        rows = list(csv.DictReader(f))
    note = (f'Duplicate-pair score, calibrated {date.today().isoformat()} on the reviewed Dec 2024 and Mar 2024, '
            'Dec 2023, 2021-22 records (itn014)')
    for r in rows:
        if r['parameter'] in values:
            r['value'] = str(values[r['parameter']])
            r['note'] = note
    buf = io.StringIO()
    writer = csv.DictWriter(buf, fieldnames=list(rows[0].keys()), lineterminator='\n')
    writer.writeheader()
    writer.writerows(rows)
    path.write_text(buf.getvalue(), encoding='utf-8')
    print(f'{path}: {len(values)} duplicate-score parameters written; load them with itn.py load-inputs')
