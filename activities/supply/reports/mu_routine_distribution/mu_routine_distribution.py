"""Routine malaria-unit distribution report for management, 2025 and 2026.

Reads the three SELECT files beside this script from datarun_meta over ssh and psql, then writes one Arabic workbook.
Rules and the run command are in README.md beside this file. Requires openpyxl:

    uv run --with openpyxl python3 activities/supply/reports/mu_routine_distribution/mu_routine_distribution.py
"""

import argparse
import csv
import io
import shlex
import subprocess
import sys
from collections import Counter, defaultdict
from datetime import date, datetime
from pathlib import Path

HERE = Path(__file__).resolve().parent
HOSTS = ['postgresql.lab', '192.168.1.210']
YEARS = (2025, 2026)
MONTHS_EN = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October',
             'November', 'December']
MONTHS_AR = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر',
             'ديسمبر']
SUPPLIER_AR = {'malaria_unit': 'وحدة الملاريا', 'nmcp_branche': 'فرع البرنامج', 'suppervission_team': 'فريق الإشراف',
               'amdd_campaign': 'حملة توزيع الأدوية', 'emergency_team': 'فريق الطوارئ', 'other_team': 'فريق آخر'}
NO_DATA = 'لا توجد بيانات'
FORM_AR = {'hf_receipt_902': 'سند استلام المرفق (902)', 'disbursement_invoice_903': 'سند صرف (903)'}


def query(name):
    """Run one SELECT file on the analytics server and return its CSV rows as dicts."""
    remote = 'sudo -u postgres psql -X -q -d datarun_meta -v ON_ERROR_STOP=1'
    sql = (HERE / name).read_text(encoding='utf-8')
    for host in HOSTS:
        result = subprocess.run(['ssh', '-o', 'BatchMode=yes', '-o', 'ConnectTimeout=10', f'nmcp@{host}', remote],
                                input=sql, capture_output=True, text=True)
        if result.returncode == 255:  # ssh could not reach this host; try the next one
            continue
        if result.returncode != 0:
            sys.exit(f'{name}: psql failed\n{result.stderr}')
        return list(csv.DictReader(io.StringIO(result.stdout)))
    sys.exit(f'{name}: no analytics host reachable ({", ".join(HOSTS)})')


def num(value):
    return float(value) if value not in (None, '') else 0.0


def reported_month(month_name, supply_date):
    """The row's month comes from month_name; supply_date gives the year, a month later than supply_date's
    month belonging to the previous year (a December row entered in January)."""
    if month_name not in MONTHS_EN or not supply_date:
        return None
    month = MONTHS_EN.index(month_name) + 1
    entered = date.fromisoformat(supply_date[:10])
    return (entered.year - (1 if month > entered.month else 0), month)


def months_text(months):
    return '، '.join(MONTHS_AR[m - 1] for m in sorted(months)) if months else NO_DATA


def build():
    units = query('01_select_mu_units.sql')
    supply_rows = query('02_select_hf_supply_301_rows.sql')
    receipt_rows = query('03_select_receipt_invoice_rows.sql')

    # Malaria units in team-code order, and the team -> unit map.
    mu_name, mu_order, team_mu, team_code, team_method = {}, {}, {}, {}, {}
    for u in units:
        if u['mu_group_code']:
            mu_name[u['mu_group_code']] = u['mu_name_ar']
            if u['team_code']:
                mu_order[u['mu_group_code']] = min(mu_order.get(u['mu_group_code'], '99'), u['team_code'])
        if u['team_uid']:
            team_code[u['team_uid']] = u['team_code']
            team_mu[u['team_uid']] = u['mu_group_code'] or None
            team_method[u['team_uid']] = u['mu_method']
    mus = sorted(mu_name, key=lambda m: mu_order.get(m, '99'))

    qa = Counter()
    supplier = Counter()
    candidates = defaultdict(list)  # (hf, product, (year, month)) -> rows
    for r in supply_rows:
        qa['rows read'] += 1
        if not r['product_code']:
            qa['empty product rows (dropped)'] += 1
            continue
        ym = reported_month(r['month_name'], r['supply_date'])
        if ym is None:
            qa['rows without a usable month (dropped)'] += 1
            continue
        supplier[r['supply_team_type'] or 'blank'] += 1
        if r['supply_team_type'] != 'malaria_unit':
            continue
        r['ym'] = ym
        candidates[(r['hf_uid'], r['product_code'], ym)].append(r)

    # Latest form wins for one facility, product and month; repeated lines inside that form are summed.
    selected = []
    for key, rows in candidates.items():
        latest = max(rows, key=lambda r: (r['last_modified_date'], r['created_date'], r['submission_uid']))
        chosen = [r for r in rows if r['submission_uid'] == latest['submission_uid']]
        if len({r['submission_uid'] for r in rows}) > 1:
            qa['facility-product-months reported on more than one form (latest kept)'] += 1
        if len(chosen) > 1:
            qa['facility-product-months repeated inside one form (summed)'] += 1
        row = dict(latest)
        row['received'] = sum(num(r['received_quantity']) for r in chosen)
        row['redistributed'] = sum(num(r['redistributed_quantity']) for r in chosen)
        row['mu'] = team_mu.get(row['team_uid'])
        row['team_code'] = team_code.get(row['team_uid'], '')
        row['mu_method'] = team_method.get(row['team_uid'], 'team not in routine activity')
        if row['ym'][0] not in YEARS:
            qa[f'facility-product-months outside {YEARS[0]}-{YEARS[-1]} (dropped)'] += 1
            continue
        if row['mu'] is None:
            qa['facility-product-months whose team has no malaria unit (dropped)'] += 1
            continue
        if row['hf_catchment_mu_group_code'] and row['hf_catchment_mu_group_code'] != row['mu']:
            qa['facility-product-months where the facility lies in another unit\'s catchment (kept)'] += 1
        selected.append(row)

    products = {}
    qty = defaultdict(lambda: [0.0, 0.0])  # (mu, product, year) -> [received, redistributed]
    hf_reported, hf_received, hf_redistributed = defaultdict(set), defaultdict(set), defaultdict(set)
    months = defaultdict(set)
    for r in selected:
        year = r['ym'][0]
        products[r['product_code']] = r['product_name_ar'] or r['product_code']
        qty[(r['mu'], r['product_code'], year)][0] += r['received']
        qty[(r['mu'], r['product_code'], year)][1] += r['redistributed']
        hf_reported[(r['mu'], year)].add(r['hf_uid'])
        months[(r['mu'], year)].add(r['ym'][1])
        if r['received'] > 0:
            hf_received[(r['mu'], year)].add(r['hf_uid'])
        if r['redistributed'] > 0:
            hf_redistributed[(r['mu'], year)].add(r['hf_uid'])

    receipts = defaultdict(lambda: [0.0, set(), set()])  # (form, mu, category, year) -> [quantity, forms, facilities]
    for r in receipt_rows:
        mu = team_mu.get(r['team_uid'])
        year = int((r['receipt_date'] or r['created_date'])[:4])
        cell = receipts[(r['form'], mu, r['category'], year)]
        cell[0] += num(r['quantity'])
        cell[1].add(r['submission_uid'])
        cell[2].add(r['hf_uid'])

    latest_form = max((r['created_date'] for r in supply_rows), default='')[:10]
    return dict(mus=mus, mu_name=mu_name, products=products, qty=qty, hf_reported=hf_reported,
                hf_received=hf_received, hf_redistributed=hf_redistributed, months=months, selected=selected,
                receipts=receipts, qa=qa, supplier=supplier, latest_form=latest_form, team_method=team_method,
                team_code=team_code)


def write(d, out):
    from openpyxl import Workbook
    from openpyxl.styles import Alignment, Font, PatternFill

    bold = Font(bold=True)
    head_fill = PatternFill('solid', fgColor='DDEBF7')
    total_fill = PatternFill('solid', fgColor='F2F2F2')
    wb = Workbook()

    def sheet(title, header, rows, widths, first=False):
        ws = wb.active if first else wb.create_sheet()
        ws.title = title
        ws.sheet_view.rightToLeft = True
        ws.append(header)
        for c in ws[1]:
            c.font, c.fill = bold, head_fill
            c.alignment = Alignment(wrap_text=True, vertical='center')
        for row in rows:
            ws.append(row)
        for i, w in enumerate(widths):
            ws.column_dimensions[chr(65 + i)].width = w
        ws.freeze_panes = 'A2'
        return ws

    mus, name = d['mus'], d['mu_name']
    y1, y2 = YEARS
    with_data = [m for m in mus if any(d['hf_reported'].get((m, y)) for y in YEARS)]
    without = [name[m] for m in mus if m not in with_data]

    # Read me
    qa_lines = [f'{k}: {v}' for k, v in d['qa'].items()]
    sup_lines = [f'{SUPPLIER_AR.get(k, k)}: {v} سطر' for k, v in d['supplier'].most_common()]
    fallback = [f'الفريق {d["team_code"][t]} ← الفريق {m.removeprefix("sibling team ")}'
                for t, m in d['team_method'].items() if m.startswith('sibling')]
    first = min((r['ym'] for r in d['selected']), default=None)
    start = f'{MONTHS_AR[first[1] - 1]} {first[0]}' if first else NO_DATA
    other_forms = defaultdict(set)
    for (form, m, _c, _y) in d['receipts']:
        if m not in with_data:
            other_forms[m].add(FORM_AR[form])
    other_lines = [f'{name.get(m, "فريق غير مرتبط بوحدة")}: لا توجد لها استمارات إمداد شهري، ولديها '
                   f'{"، ".join(sorted(f))} في ورقة السندات.' for m, f in other_forms.items()]
    readme = [
        ['الأدوية المعاد توزيعها عبر وحدات الملاريا – العمل الروتيني (خارج الحملة) – ٢٠٢٥ و٢٠٢٦'],
        [f'تاريخ الإعداد: {datetime.now():%Y-%m-%d} — آخر استمارة في البيانات: {d["latest_form"]}'],
        [],
        ['المصدر'],
        ['استمارة الإمداد الشهري للمرافق (health_facility_supply_301) ضمن نشاط وحدات الملاريا الروتيني، '
         'وتُعتمد الاستمارات التي "فريق الإمداد" فيها = وحدة الملاريا. استمارات الحملة غير مشمولة.'],
        ['الكميات'],
        ['"مستلم": ما استلمه المرفق خلال الشهر من الوحدة. "الكمية المعاد توزيعها": الحقل الذي يحمل هذا الاسم '
         'في الاستمارة، ويُعرض كما سُجّل.'],
        ['تنبيه: الوحدات لا تستخدم الحقلين بنفس الطريقة؛ بعضها يسجل ما سلّمته للمرفق في "الكمية المعاد توزيعها" '
         'وبعضها في "مستلم" وبعضها في الاثنين معًا، لذلك يُعرض العمودان جنبًا إلى جنب ولا يُجمعان.'],
        ['الكميات بوحدة كل صنف (شريط، كاسيت، أمبولة، قرص) ولا تُجمع بين الأصناف.'],
        ['الشهر والسنة'],
        ['الشهر من حقل "الشهر" في سطر الصنف، والسنة من تاريخ السطر (شهر ديسمبر المُدخل في يناير يُحسب للسنة السابقة).'],
        ['التكرار'],
        ['إذا ورد نفس المرفق والصنف والشهر في أكثر من استمارة تُعتمد آخر استمارة فقط.'],
        ['الوحدة'],
        ['تُنسب الكمية للوحدة التي قام فريقها بالزيارة (مستخدم الفريق ← مجموعة موظفي الوحدة). '
         'عمود "وحدة نطاق المرفق" في التفاصيل يبيّن الوحدة التي يقع المرفق ضمن نطاقها الجغرافي.'],
        *([['فرق نُسبت عبر الفريق المرافق لعدم ربط مستخدمها بمجموعة وحدة: ' + '؛ '.join(fallback)]] if fallback else []),
        ['عدد المرافق'],
        ['المرافق التي استلمت كمية أكبر من صفر من أي صنف عبر الوحدة. المرفق الذي خدمته وحدتان يُحسب لكل منهما، '
         'لذلك قد لا يساوي الإجمالي مجموع الوحدات.'],
        ['التغطية'],
        [f'أول شهر في البيانات: {start}، فجدول {y1} لا يغطي السنة كاملة؛ الأشهر المغطاة لكل وحدة في ورقة '
         f'"عدد المرافق". عدد الوحدات المسجلة: {len(mus)}؛ وحدات بلا استمارات إمداد شهري: '
         f'{"، ".join(without) if without else "لا يوجد"}.'],
        *[[line] for line in other_lines],
        ['ورقة السندات'],
        ['سندات استلام المرفق (902) وسندات الصرف (903) سجل منفصل للتحقق فقط، بفئات ووحدات السند (عبوات)، ولا تُجمع '
         'مع الجداول الرئيسية. اتجاه سند الصرف (من أين وإلى أين) غير مؤكد بعد.'],
        [],
        ['ملاحظات الجودة (للفريق الفني)'],
        *[[line] for line in sup_lines],
        *[[line] for line in qa_lines],
    ]
    ws = sheet('اقرأني', [readme[0][0]], readme[1:], [140], first=True)
    for row in ws.iter_rows():
        for c in row:
            c.alignment = Alignment(wrap_text=True, vertical='top')
            if c.value in ('المصدر', 'الكميات', 'الشهر والسنة', 'التكرار', 'الوحدة', 'عدد المرافق', 'التغطية',
                           'ورقة السندات', 'ملاحظات الجودة (للفريق الفني)'):
                c.font = bold

    # Quantities by unit, product and year
    rows = []
    for m in mus:
        prods = sorted({p for (mu, p, _y) in d['qty'] if mu == m}, key=lambda p: d['products'][p])
        if not prods:
            rows.append([name[m], NO_DATA, None, None, None, None])
        for p in prods:
            a, b = d['qty'].get((m, p, y1), [0, 0]), d['qty'].get((m, p, y2), [0, 0])
            rows.append([name[m], d['products'][p], a[0], b[0], a[1], b[1]])
    total_rows = []
    for p in sorted(d['products'], key=lambda p: d['products'][p]):
        sums = [sum(v[i] for (mu, pp, y), v in d['qty'].items() if pp == p and y == yr) for i in (0, 1) for yr in YEARS]
        total_rows.append(['إجمالي جميع الوحدات', d['products'][p], sums[0], sums[1], sums[2], sums[3]])
    ws = sheet('الكميات', ['الوحدة', 'الصنف', f'مستلم {y1}', f'مستلم {y2}', f'الكمية المعاد توزيعها {y1}',
                           f'الكمية المعاد توزيعها {y2}'], rows + total_rows, [36, 34, 14, 14, 22, 22])
    for row in ws.iter_rows(min_row=len(rows) + 2):
        for c in row:
            c.fill, c.font = total_fill, bold

    # Facilities by unit and year
    rows = []
    for m in mus:
        if m not in with_data:
            rows.append([name[m], NO_DATA] + [None] * 7)
            continue
        rows.append([name[m]] + [len(d['hf_received'].get((m, y), ())) for y in YEARS]
                    + [len(d['hf_redistributed'].get((m, y), ())) for y in YEARS]
                    + [len(d['hf_reported'].get((m, y), ())) for y in YEARS]
                    + [months_text(d['months'].get((m, y))) for y in YEARS])
    union = lambda sets, y: len(set().union(*[s for (mu, yy), s in sets.items() if yy == y]))
    rows.append(['إجمالي المرافق (بدون تكرار)'] + [union(d['hf_received'], y) for y in YEARS]
                + [union(d['hf_redistributed'], y) for y in YEARS] + [union(d['hf_reported'], y) for y in YEARS]
                + [None, None])
    ws = sheet('عدد المرافق', ['الوحدة', f'مرافق استلمت {y1}', f'مرافق استلمت {y2}',
                               f'مرافق لها كمية معاد توزيعها {y1}', f'مرافق لها كمية معاد توزيعها {y2}',
                               f'مرافق أبلغت {y1}', f'مرافق أبلغت {y2}', f'الأشهر المغطاة {y1}',
                               f'الأشهر المغطاة {y2}'], rows, [36, 14, 14, 18, 18, 12, 12, 40, 60])
    for c in ws[ws.max_row]:
        c.fill, c.font = total_fill, bold

    # Selected rows
    rows = [[name.get(r['mu'], ''), r['team_code'], r['hf_code'], r['hf_name'],
             name.get(r['hf_catchment_mu_group_code'], ''), d['products'][r['product_code']],
             f'{r["ym"][0]}-{r["ym"][1]:02d}', r['received'], r['redistributed'], r['submission_uid'],
             r['created_date'][:10]]
            for r in sorted(d['selected'], key=lambda r: (d['mus'].index(r['mu']), r['hf_code'] or '', r['ym'],
                                                         d['products'][r['product_code']]))]
    sheet('التفاصيل', ['الوحدة', 'الفريق', 'رمز المرفق', 'المرفق', 'وحدة نطاق المرفق', 'الصنف', 'الشهر', 'مستلم',
                       'الكمية المعاد توزيعها', 'رقم الاستمارة', 'تاريخ الاستمارة'],
          rows, [32, 8, 11, 30, 32, 30, 9, 9, 12, 14, 13])

    # Receipt form cross-check
    rows = [[FORM_AR[form], name.get(m, 'فريق غير مرتبط بوحدة'), cat, yr, v[0], len(v[1]), len(v[2])]
            for (form, m, cat, yr), v in sorted(d['receipts'].items(),
                                                key=lambda kv: (kv[0][0], mus.index(kv[0][1]) if kv[0][1] in mus
                                                                else 99, kv[0][3], kv[0][2]))]
    sheet('السندات', ['السند', 'الوحدة', 'الفئة (كما في السند)', 'السنة', 'الكمية (عبوات السند)', 'عدد السندات',
                      'عدد المرافق'], rows, [22, 36, 24, 8, 18, 12, 12])

    out.parent.mkdir(parents=True, exist_ok=True)
    wb.save(out)


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument('--out', type=Path,
                        default=Path.home() / 'supply_outputs' / f'mu_routine_distribution_{date.today()}.xlsx')
    args = parser.parse_args()
    d = build()
    write(d, args.out)
    print(f'wrote {args.out}')
    print(f'latest 301 form: {d["latest_form"]}; selected facility-product-months: {len(d["selected"])}')
    for k, v in d['qa'].items():
        print(f'  {k}: {v}')
    print('  supplier lines: ' + ', '.join(f'{k}={v}' for k, v in d['supplier'].most_common()))
    for m in d['mus']:
        rec = [sum(v[0] for (mu, _p, y), v in d['qty'].items() if mu == m and y == yr) for yr in YEARS]
        hfs = [len(d['hf_received'].get((m, yr), ())) for yr in YEARS]
        print(f'  {d["mu_name"][m]}: received {rec}, facilities received {hfs}')


if __name__ == '__main__':
    main()
