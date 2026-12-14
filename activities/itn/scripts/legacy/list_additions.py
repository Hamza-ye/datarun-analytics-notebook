"""Roadmap A8: the households to add to DataRun's lists, in the reference loader's file format, with a name-free record
of each addition.

Takes the baseline's default-selection households that DataRun does not list yet (lists_2026/baseline_households.tsv),
on localities DataRun assigns now. Our work follows the assignments; route differences are for operations (owner,
2026-12-14). Each household gets the loader's uid (data-run-api scripts/reference/extract-households.py, stable_uid)
from its source key:
- `house_uuid` when a planning workbook holds the household, as the planning workbooks were loaded;
- else its history row's `_src_file|_src_object|_src_row`, as the history files were loaded.

Each addition is marked by whether the planners worked its district and its locality. Planner coverage is the localities
of the three planning files (Hajjah 2023, Amran and Hajjah, the Mar 2024 target sheet); a planner district holds at
least one of them.

Writes:
- <LISTS_DIR>/additions_<DATE>.csv on the drive, in the loader's columns (id, uid, org_unit_code, display_name,
  source_key). It holds names.
- <RECORD_CSV> (inputs/itn_list_additions.csv), one name-free row per addition: date, uid, locality, district,
  planner_district, planner_locality, base campaign and source key kind. Rows of earlier dates are kept.

Usage: python list_additions.py <LEGACY_ROOT> <ASSIGNED_CODES> <LOADER_PY> <DATE> <RECORD_CSV>
"""
import csv
import importlib.util
import sys
from collections import Counter, defaultdict
from pathlib import Path

X = 'extracted/xlsx/'
PLANNER_FILES = [  # (sheet, code columns)
    (X + 'ملف التخطيط لحجة 2026 بيانات 2023/على مستوى المنزل.tsv', ('ppcc', 'ucode')),
    (X + 'ملف التخطيط عمران حجة 2026/على مستوى المنزل.tsv', ('ppcc', 'ucode')),
    (X + 'ملف التخطيط حملة حجة الحديدة تعزز مارس 2024/منازل مستهدف حملة 2026.tsv', ('ppcc',)),
]
PLANNING_COPY = {'2023-12': X + 'ملف التخطيط لحجة 2026 بيانات 2023/على مستوى المنزل.tsv',
                 '2022-10': X + 'ملف التخطيط عمران حجة 2026/على مستوى المنزل.tsv',
                 '2024-03': X + 'ملف التخطيط حملة حجة الحديدة تعزز مارس 2024/teamhouses.tsv'}
RECORD = ['added_on', 'uid', 'locality_code', 'district_code', 'planner_district', 'planner_locality', 'base_campaign',
          'source_key_kind']


def tsv(path):
    with open(path, encoding='utf-8') as f:
        yield from csv.DictReader(f, delimiter='\t')


def main(root, assigned_codes, loader_path, date, record_csv):
    csv.field_size_limit(sys.maxsize)
    root = Path(root)
    spec = importlib.util.spec_from_file_location('datarun_loader', loader_path)
    loader = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(loader)
    assigned = {line.strip() for line in open(assigned_codes, encoding='utf-8') if line.strip()}
    planner = set()
    for path, cols in PLANNER_FILES:
        for r in tsv(root / path):
            planner.update((r.get(c) or '').strip() for c in cols if len((r.get(c) or '').strip()) >= 11)
    planner_districts = {c[:4] for c in planner}

    base = [r for r in tsv(root / 'lists_2026' / 'baseline_households.tsv')
            if r['default_selection'] == 'yes' and not r['datarun_uid']]
    skipped = Counter(r['route_locality_code'] for r in base if r['route_locality_code'] not in assigned)
    base = [r for r in base if r['route_locality_code'] in assigned]
    # the source key: the planning workbook's house_uuid as written, else the history row's lineage
    in_copy = defaultdict(dict)
    for campaign, path in PLANNING_COPY.items():
        for r in tsv(root / path):
            key = (r.get('house_uuid') or '').strip()
            if key:
                in_copy[campaign][key.lower()] = key
    want = defaultdict(set)
    for r in base:
        want[r['history']].add(int(r['history_row']))
    lineage = {}
    for folder, rows in want.items():
        for n, h in enumerate(tsv(root / 'history' / folder / 'households.tsv'), start=1):
            if n in rows:
                lineage[(folder, str(n))] = '|'.join((h.get(c) or '').strip() for c in ('_src_file', '_src_object', '_src_row'))
    existing = {r['uid'] for r in tsv(root / 'lists_2026' / 'as_built_entries.tsv')}

    out, record = [], []
    for r in base:
        house = in_copy.get(r['base_campaign'], {}).get(r['household_key'].lower())
        key, kind = (house, 'house_uuid') if house else (lineage[(r['history'], r['history_row'])], 'history row')
        uid = loader.stable_uid(key)
        assert uid not in existing, ('uid already on DataRun', uid)
        loc = r['route_locality_code']
        out.append([loader.new_ulid(), uid, loc, r['household_name'], key])
        record.append([date, uid, loc, loc[:4], 'yes' if loc[:4] in planner_districts else 'no',
                       'yes' if loc in planner else 'no', r['base_campaign'], kind])
    assert len({o[1] for o in out}) == len(out), 'repeated uid'
    path = root / 'lists_2026' / f'additions_{date}.csv'
    with open(path, 'w', encoding='utf-8', newline='') as f:
        w = csv.writer(f)
        w.writerow(['id', 'uid', 'org_unit_code', 'display_name', 'source_key'])
        w.writerows(out)
    kept = []
    if Path(record_csv).exists():
        kept = [r for r in csv.DictReader(open(record_csv, encoding='utf-8')) if r['added_on'] != date]
    with open(record_csv, 'w', encoding='utf-8', newline='') as f:
        w = csv.writer(f, lineterminator='\n')
        w.writerow(RECORD)
        w.writerows([[k[c] for c in RECORD] for k in kept] + record)
    print(f'{path}: {len(out)} households on {len({o[2] for o in out})} localities; left out, not assigned: {dict(skipped)}')
    for k, n in sorted(Counter((x[4], x[5], x[6], x[7]) for x in record).items()):
        print(f'  planner district {k[0]}, planner locality {k[1]}, base {k[2]}, key {k[3]}: {n}')


if __name__ == '__main__':
    main(*sys.argv[1:6])
