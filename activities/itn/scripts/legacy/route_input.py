"""Roadmap A8, step L2: a route edition as a versioned, name-free input (inputs/itn_route.csv).

Reads one edition's route sheet, as extracted with row lineage (for edition 7:
`extracted/xlsx/خط السير للثلاث المراحل 2026 اخير 7/Sheet3.tsv`). Writes its rows into the input, keeping the rows of
other editions, so each edition stays comparable with the next. The route is the source of truth for what the campaign
targets (owner, 2026-11-26): rows with `exclude` = 1 are not targeted. Names and coordinates are left out; places come
from DataRun's org units by code.

Editions: 7, route edition 7 (`خط السير للثلاث المراحل 2026 اخير 7`, Sheet3, file 2026-11-20); 8, operations' final
route of 2026-11-21 (`itns_target.xlsx`, Sheet1), which DataRun production follows.

Usage: python route_input.py <ROUTE_TSV> <EDITION> <INPUT_CSV>
"""
import csv
import sys
from pathlib import Path

COLUMNS = ['route_version', 'sheet_row', 'phase', 'team_number', 'supervisor_code', 'warehouse_number', 'work_day',
           'locality_code', 'population', 'nets', 'exclude', 'sort_order']
# input column -> the route sheet's column, first found; editions name a few columns differently (edition 7 `pop`, the
# final route `population`), and a sheet without `exclude` targets every row
SOURCE = {'sheet_row': ('_src_row',), 'phase': ('phase',), 'team_number': ('team_number',),
          'supervisor_code': ('super_code',), 'warehouse_number': ('warehouse_number',), 'work_day': ('work_day',),
          'locality_code': ('PPC',), 'population': ('pop', 'population'), 'nets': ('itns',), 'exclude': ('exclude',),
          'sort_order': ('sort_order',)}
DEFAULT = {'exclude': '0', 'sort_order': ''}


def whole(text):
    """Numbers as whole-number text (the extract writes Excel numbers as 12.0); other text as is."""
    text = (text or '').strip()
    try:
        number = float(text)
        return str(int(number)) if number == int(number) else text
    except ValueError:
        return text


def main(route_tsv, edition, out):
    out = Path(out)
    kept = []
    if out.exists():
        with open(out, encoding='utf-8') as f:
            kept = [r for r in csv.DictReader(f) if r['route_version'] != edition]
    with open(route_tsv, encoding='utf-8') as f:
        reader = csv.DictReader(f, delimiter='\t')
        found = {c: next((n for n in names if n in reader.fieldnames), None) for c, names in SOURCE.items()}
        missing = [c for c, n in found.items() if n is None and c not in DEFAULT]
        if missing:
            sys.exit(f'{route_tsv}: no column for {", ".join(missing)}')
        new = [{'route_version': edition, **{c: (whole(r.get(n)) if n else DEFAULT[c]) for c, n in found.items()}}
               for r in reader]
    rows = sorted(kept + new, key=lambda r: (r['route_version'], int(r['sheet_row'])))
    with open(out, 'w', encoding='utf-8', newline='') as f:
        w = csv.DictWriter(f, fieldnames=COLUMNS, lineterminator='\n')
        w.writeheader()
        w.writerows(rows)
    targeted = [r for r in new if r['exclude'] == '0']
    print(f'{out}: edition {edition}, {len(new)} rows, {len(targeted)} targeted on '
          f'{len({r["locality_code"] for r in targeted})} localities; {len(kept)} rows of other editions kept')


if __name__ == '__main__':
    main(*sys.argv[1:4])
