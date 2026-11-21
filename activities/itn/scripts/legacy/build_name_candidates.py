"""Build candidate household-name lists for ITNS2026 localities not covered by the three 2026 planning files.

Selection (agreed with the activity owner): for 2026 localities absent from the three
`.review/legacy/2026/itns-2026-names/` workbooks, take households from the extracted legacy
sources, preferring reviewed data and the latest campaign that covered the locality.

Writes <OUT>/candidates_2026_names.xlsx with one sheet per candidate set, readable by
data-run-api scripts/reference/extract-households.py (headers ppcc, hname, house_uuid and an
`exclu...` column), plus <OUT>/locality_summary.tsv. Source values are copied unchanged.

Usage: python build_name_candidates.py <EXTRACTED_ROOT> <OUT_DIR> <DR_ASSIGN_CSV> <ROUTE_CSV> <LOADED_REF_CSV>
  DR_ASSIGN_CSV: ITNS2026 assignments with ou_code, gov, district
  ROUTE_CSV: 2026 route rows with الكود, المنازل, الوضع
  LOADED_REF_CSV: reference entries per org unit code (ou_code) already in DataRun
"""
import csv
import os
import sys
from collections import Counter, defaultdict

import openpyxl

ROOT, OUT, DR_ASSIGN, ROUTE, LOADED = sys.argv[1:6]
os.makedirs(OUT, exist_ok=True)
csv.field_size_limit(1 << 30)
A = 'xlsx/ملف التخطيط حملة حجة الحديدة تعزز مارس 2024/'
B = 'xlsx/ملف التخطيط عمران حجة 2026/'
C = 'xlsx/ملف التخطيط لحجة 2026 بيانات 2023/'
THREE = [A + 'منازل مستهدف حملة 2026.tsv', A + 'teamhouses.tsv', B + 'على مستوى المنزل.tsv', B + 'Sheet4.tsv',
         C + 'على مستوى المنزل.tsv']
CONTEXT = ['couponid', 'population', 'bednet', 'district_da', 'village_da', 'subvillage_da', 'dtime']
LINEAGE = ['_src_file', '_src_object', '_src_row']


def tsv(path):
    with open(os.path.join(ROOT, path), encoding='utf-8', newline='') as f:
        yield from csv.DictReader(f, delimiter='\t', quoting=csv.QUOTE_NONE)


localities = {}
with open(DR_ASSIGN, encoding='utf-8', newline='') as f:
    for r in csv.DictReader(f):
        localities.setdefault(r['ou_code'], (r['gov'], r['district']))
route = defaultdict(lambda: [0.0, set()])
with open(ROUTE, encoding='utf-8', newline='') as f:
    for r in csv.DictReader(f):
        try:
            route[r['الكود']][0] += float(r['المنازل'] or 0)
        except ValueError:
            pass
        if (r.get('الوضع') or '').strip():
            route[r['الكود']][1].add(r['الوضع'].strip())
with open(LOADED, encoding='utf-8', newline='') as f:
    loaded = {r['ou_code'] for r in csv.DictReader(f)}
in_three = {r['ppcc'] for p in THREE for r in tsv(p)}
in_a_target = {r['ppcc'] for r in tsv(THREE[0])}

# Candidate sets, in order of preference per locality: (sheet, source TSV, row filter, extra columns)
SETS = [
    ('in_A_households_not_target', A + 'teamhouses.tsv',
     lambda r: r['ppcc'] in localities and r['ppcc'] not in in_a_target, ['exclude', 'exclude2', 'reviewed']),
    ('hodeidah_2022_reviewed', 'ITNSDEC2024/houses_new_hamza.tsv',
     lambda r: r['ppcc'] in localities and r['ppcc'] not in in_three, ['exclude']),
    ('hajjah_dec2023_raw', 'ITNSHajjaDec2023/houses.tsv',
     lambda r: r['ppcc'] in localities and r['ppcc'] not in in_three, ['excluded']),
]
taken = set()
book = openpyxl.Workbook(write_only=True)
stats = {}
source_of = {}
for sheet, path, keep, extra in SETS:
    rows = [r for r in tsv(path) if keep(r) and r['ppcc'] not in taken]
    codes = {r['ppcc'] for r in rows}
    taken |= codes
    for c in codes:
        source_of[c] = sheet
    exclusion = [c for c in extra if 'exclu' in c] or ['exclude']
    header = ['ppcc', 'hname', 'house_uuid'] + exclusion + [c for c in extra if c not in exclusion] + CONTEXT + LINEAGE
    ws = book.create_sheet(sheet)
    ws.append(header)
    parts = Counter()
    for r in rows:
        ws.append([r.get(c, '') if c in r else ('' if c in exclusion else '') for c in header])
        n = len((r.get('hname') or '').split())
        parts['empty' if n == 0 else '1-3 parts' if n < 4 else '4+ parts'] += 1
    stats[sheet] = {'rows': len(rows), 'localities': len(codes), 'name_parts': dict(parts),
                    'excluded_rows': sum(1 for r in rows if any((r.get(c) or '0') not in ('', '0', '(blank)') for c in exclusion if c in r))}

# Locality summary for every 2026 locality outside the loaded names and the three files
summary_path = os.path.join(OUT, 'locality_summary.tsv')
with open(summary_path, 'w', encoding='utf-8', newline='') as f:
    w = csv.writer(f, delimiter='\t', lineterminator='\n')
    w.writerow(['ou_code', 'gov', 'district', 'names_loaded_in_datarun', 'in_three_files', 'candidate_sheet', 'route_houses', 'route_status'])
    for code, (gov, district) in sorted(localities.items(), key=lambda kv: (kv[1], kv[0])):
        if code in in_three and code not in source_of:
            continue
        w.writerow([code, gov, district, 'yes' if code in loaded else 'no', 'yes' if code in in_three else 'no',
                    source_of.get(code, ''), int(route[code][0]), ' / '.join(sorted(route[code][1]))])
book.save(os.path.join(OUT, 'candidates_2026_names.xlsx'))
for k, v in stats.items():
    print(k, v)
