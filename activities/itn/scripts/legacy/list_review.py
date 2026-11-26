"""Roadmap A8, step L4: the review workbook of the differences between the baseline and DataRun's lists, for the owner's
decisions.

Reads the baseline and the as-built match on the drive (lists_2026/baseline_households.tsv, as_built_entries.tsv),
the conformed histories, the Hajjah planning sheet and the GIS list, and writes lists_2026/l4_review.xlsx with these
sheets:
  ملخص           counts per phase and district: baseline, default selection, on DataRun, to add, to review
  للإضافة        default-selection households DataRun does not list (with names)
  للمراجعة       DataRun entries outside the default selection, on localities route 7 does not target, or with no
                 reviewed record (with names)
  بانتظار_GIS    the places awaiting GIS staff (itn019)
The workbook holds household names, so it stays on the drive. Decisions taken from it are recorded in the repository
by code and key.

Requires openpyxl, for example: uv run --with openpyxl python list_review.py <LEGACY_ROOT> <ORG_UNITS_TSV>
"""
import csv
import sys
from collections import Counter, defaultdict
from pathlib import Path

from openpyxl import Workbook
from openpyxl.styles import Font

HAJJAH_PLAN = 'extracted/xlsx/ملف التخطيط لحجة 2026 بيانات 2023/على مستوى المنزل.tsv'


def tsv(path):
    with open(path, encoding='utf-8') as f:
        yield from csv.DictReader(f, delimiter='\t')


def sheet(wb, title, header, rows):
    ws = wb.create_sheet(title)
    ws.sheet_view.rightToLeft = True
    ws.append(header)
    for c in ws[1]:
        c.font = Font(bold=True)
    for r in rows:
        ws.append(r)
    ws.freeze_panes = 'A2'
    ws.auto_filter.ref = ws.dimensions
    return ws


def main(root, org_units):
    csv.field_size_limit(sys.maxsize)
    root = Path(root)
    lists = root / 'lists_2026'
    units = {u['org_unit_code']: u for u in tsv(org_units)}

    def place(code):
        u = units.get(code, {})
        sd = units.get(u.get('parent_code', ''), {})
        d = units.get(sd.get('parent_code', ''), {})
        return d.get('org_unit_name', ''), sd.get('org_unit_name', ''), u.get('org_unit_name', '')

    base = list(tsv(lists / 'baseline_households.tsv'))
    entries = list(tsv(lists / 'as_built_entries.tsv'))
    by_row = {(r['history'], r['history_row']): r for r in base}
    route_localities = {r['route_locality_code'] for r in base}
    # names of history rows that DataRun lists but the baseline leaves out
    wanted = defaultdict(set)
    for e in entries:
        if e['history_row'] and (e['history_campaign'], e['history_row']) not in by_row:
            wanted[e['history_campaign']].add(int(e['history_row']))
    history_name = {}
    for folder, rows in wanted.items():
        for n, r in enumerate(tsv(root / 'history' / folder / 'households.tsv'), start=1):
            if n in rows:
                history_name[(folder, str(n))] = (r.get('household_name', ''), r.get('population', ''), r.get('nets', ''))
    plan_name = {}
    for r in tsv(root / HAJJAH_PLAN):
        plan_name[r.get('_src_row', '')] = (r.get('hname', ''), r.get('population', ''), r.get('bednet', ''))

    to_add = [r for r in base if r['default_selection'] == 'yes' and not r['datarun_uid']]
    review = []
    for r in base:
        if r['datarun_uid'] and r['default_selection'] == 'no':
            review.append(('على قائمة داتا رن لكنه مستبعد في الأساس', r['route_locality_code'], r['household_name'], r['population'],
                           r['nets'], r['planner_marks'] or ('حذفته المراجعة' if r['removed_by_review'] == 'yes' else ''), r['datarun_uid']))
    for e in entries:
        key = (e['history_campaign'], e['history_row'])
        if e['history_row'] and key not in by_row:
            name, pop, nets = history_name.get(key, ('', '', ''))
            reason = ('قرية ليست في خط السير 7' if e['locality_code'] not in route_localities else 'غير موجود في الأساس')
            review.append((reason, e['locality_code'], name, pop, nets, e['source'], e['uid']))
        elif not e['history_row']:
            name, pop, nets = plan_name.get(e['source_row'].replace('row ', ''), ('', '', ''))
            review.append(('لا يوجد سجل بعد المراجعة (من ملف التخطيط فقط)', e['locality_code'], name, pop, nets, e['source'], e['uid']))

    wb = Workbook()
    wb.remove(wb.active)
    summary = defaultdict(Counter)
    for r in base:
        k = (r['route_phase'], place(r['route_locality_code'])[0])
        summary[k]['baseline'] += 1
        summary[k]['selection'] += r['default_selection'] == 'yes'
        summary[k]['on_datarun'] += bool(r['datarun_uid'])
        summary[k]['to_add'] += r['default_selection'] == 'yes' and not r['datarun_uid']
    for reason, code, *_ in review:
        k = (next((b['route_phase'] for b in base if b['route_locality_code'] == code), ''), place(code)[0])
        summary[k]['to_review'] += 1
    sheet(wb, 'ملخص', ['المرحلة', 'المديرية', 'منازل الأساس', 'المختار افتراضياً', 'على قائمة داتا رن', 'للإضافة', 'للمراجعة'],
          [[p, d, c['baseline'], c['selection'], c['on_datarun'], c['to_add'], c['to_review']] for (p, d), c in sorted(summary.items())])
    sheet(wb, 'للإضافة', ['المرحلة', 'المديرية', 'العزلة', 'رمز القرية', 'القرية', 'اسم رب الأسرة', 'رقم الكرت', 'الأفراد',
                          'الناموسيات', 'الحملة الأساس', 'القاعدة'],
          [[r['route_phase'], *place(r['route_locality_code'])[:2], r['route_locality_code'], place(r['route_locality_code'])[2],
            r['household_name'], r['card_number'], r['population'], r['nets'], r['base_campaign'], r['rule']] for r in to_add])
    sheet(wb, 'للمراجعة', ['السبب', 'المديرية', 'العزلة', 'رمز القرية', 'القرية', 'اسم رب الأسرة', 'الأفراد', 'الناموسيات',
                           'المصدر أو العلامة', 'معرف داتا رن'],
          [[reason, *place(code)[:2], code, place(code)[2], name, pop, nets, mark, uid]
           for reason, code, name, pop, nets, mark, uid in review])
    gis = list(csv.DictReader(open(lists / 'gis_confirmation_village_locality.csv', encoding='utf-8-sig')))
    if gis:
        sheet(wb, 'بانتظار_GIS', list(gis[0].keys()), [list(r.values()) for r in gis])
    out = lists / 'l4_review.xlsx'
    wb.save(out)
    print(f'{out}: to add {len(to_add)}, to review {len(review)} ({dict(Counter(r[0] for r in review))}), GIS pending {len(gis)}')


if __name__ == '__main__':
    main(*sys.argv[1:3])
