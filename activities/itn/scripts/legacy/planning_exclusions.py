"""The 2026 planning files' household exclusions, per locality (roadmap D3).

The planners marked households to leave out of the 2026 lists, mostly where they doubted that one family had been split
into several households; the owner finished the remaining localities the same way (itn003). Their criteria are not
fully known, so the codes are kept as written. Which mark the import into DataRun applied was measured against the
DataRun lists (itn016):
  Hajjah 2026 file from 2023 data   `exclude` other than 0 or empty
  Amran and Hajjah 2026 file        `exclude` other than 0 or empty
  file built from Mar 2024          `exclude` = 1, on its 2026 target sheet
Reads the extracted planning sheets (no names are read into the output) and writes one row per locality and source:
locality_code, source, households, people, nets, excluded_households, excluded_people, excluded_nets, excluded_codes
(code:count pairs). The tracked input is activities/itn/inputs/itn_planning_exclusion.csv, loaded by
`itn.py load-inputs`; do not edit it by hand.

Usage: python planning_exclusions.py <EXTRACTED_ROOT> <OUT>
  (<EXTRACTED_ROOT>/xlsx/<planning workbook>/<sheet>.tsv, as listed in its manifest_xlsx.tsv)
"""
import csv
import sys
from collections import Counter, defaultdict
from pathlib import Path

SOURCES = [  # (source, workbook folder, sheet, locality column, people column, nets column, excluded rule)
    ('hajjah_2023', 'ملف التخطيط لحجة 2026 بيانات 2023', 'على مستوى المنزل', 'ppcc', 'population', 'bednet',
     lambda r: (r.get('exclude') or '').strip() not in ('', '0')),
    ('amran_hajjah', 'ملف التخطيط عمران حجة 2026', 'على مستوى المنزل', 'ppcc', 'population', 'bednet',
     lambda r: (r.get('exclude') or '').strip() not in ('', '0')),
    ('mar2024_based', 'ملف التخطيط حملة حجة الحديدة تعزز مارس 2024', 'منازل مستهدف حملة 2026', 'ppcc',
     'Sum of population', 'Sum of bednet', lambda r: (r.get('exclude') or '').strip() == '1'),
]


def number(text):
    try:
        return float(text)
    except (TypeError, ValueError):
        return 0.0


def main(root, out):
    csv.field_size_limit(sys.maxsize)
    rows = []
    for source, folder, sheet, code_col, people_col, nets_col, excluded in SOURCES:
        path = Path(root) / 'xlsx' / folder / f'{sheet}.tsv'
        acc = defaultdict(lambda: [0, 0.0, 0.0, 0, 0.0, 0.0, Counter()])
        with open(path, encoding='utf-8') as f:
            for r in csv.DictReader(f, delimiter='\t'):
                code = (r.get(code_col) or '').strip()
                if not code:
                    continue
                a = acc[code]
                people, nets = number(r.get(people_col)), number(r.get(nets_col))
                a[0] += 1
                a[1] += people
                a[2] += nets
                if excluded(r):
                    a[3] += 1
                    a[4] += people
                    a[5] += nets
                    a[6][(r.get('exclude') or '').strip()] += 1
        for code, a in sorted(acc.items()):
            rows.append([code, source, a[0], round(a[1]), round(a[2]), a[3], round(a[4]), round(a[5]),
                         ' '.join(f'{k}:{n}' for k, n in sorted(a[6].items()))])
        print(f'{source}: {sum(a[0] for a in acc.values())} households on {len(acc)} localities; '
              f'{sum(a[3] for a in acc.values())} excluded on {sum(1 for a in acc.values() if a[3])} localities')
    with open(out, 'w', encoding='utf-8', newline='') as f:
        w = csv.writer(f, lineterminator='\n')
        w.writerow(['locality_code', 'source', 'households', 'people', 'nets', 'excluded_households', 'excluded_people',
                    'excluded_nets', 'excluded_codes'])
        w.writerows(rows)
    print(f'{out}: {len(rows)} rows')


if __name__ == '__main__':
    main(*sys.argv[1:3])
