"""Daily briefing deck for the ITN 2026 campaign (roadmap B9), written by `itn.py briefing`: Arabic and English slides
on coverage, behind plan, quantities against plan, team pace and forecast, and household checks, for one phase.

It reads the same relations as the dashboard, with the same definitions, so its numbers match it: progress per route
share, team progress and the household fact (counted rows only). It reads aggregates only, never household names.
Every slide shows the "as of" time from itn_refresh_log. The deck is saved outside the repository: on the external
drive (itns-2026-outputs/briefing), else in ~/itn_outputs/briefing. A PDF is added when LibreOffice (`soffice`) is
installed; otherwise PowerPoint's Save as PDF gives one.

Requires python-pptx (pip install python-pptx).
"""
import shutil
import subprocess
from pathlib import Path

import itn

# Chart colours (dataviz reference palette, validated for a light surface): categorical slots in fixed order for the
# coverage states, a neutral grey for "no report", status colours for the plan bands, always beside a text label.
SURFACE, INK, INK_SECONDARY, GRID = 'FCFCFB', '0B0B0B', '52514E', 'E4E3DF'
STATE_COLOURS = [('done', '2A78D6'), ('in progress', 'EB6834'), ('rescheduled', '1BAF7A'),
                 ('closed elsewhere', 'EDA100'), ('not targeted', 'E87BA4'), ('unmapped', '008300'),
                 ('no report', 'B4B2AC')]
STATE_AR = {'done': 'منجز', 'in progress': 'قيد التنفيذ', 'rescheduled': 'مؤجل', 'closed elsewhere': 'أغلق بطريقة أخرى',
            'not targeted': 'لم يستهدف', 'unmapped': 'غير معروف', 'no report': 'لا بلاغ'}
BAND = {'in band': ('0CA30C', 'ضمن النطاق'), 'wide band': ('FAB219', 'ضمن النطاق الأوسع'),
        'outside': ('D03B3B', 'خارج النطاق')}
FLAG_LABELS = {  # household flag -> English / Arabic label
    'flag_entry_repeated': ('Same list entry twice', 'نفس الاسم من القائمة مرتين'),
    'flag_card_name_tier1': ('Same card and name', 'نفس الكرت والاسم'),
    'flag_card_tier2': ('Same card number', 'نفس رقم الكرت'),
    'flag_name_and_counts': ('Same name, people and nets', 'نفس الاسم والأفراد والناموسيات'),
    'flag_name_tier3': ('Same name', 'نفس الاسم'),
    'flag_team_card_name_tier4': ('Same team, card and name', 'نفس الفريق والكرت والاسم'),
    'flag_new_name_listed': ('New name already on the list', 'اسم جديد موجود في القائمة'),
    'flag_family_split': ('Father and son split', 'انقسام أب وابن'),
    'flag_family_split_son_new': ('Father and son split, son new', 'انقسام أب وابن، الابن جديد'),
    'flag_nonsense_name': ('Nonsense name', 'اسم غير مفهوم'),
    'flag_name_reused_by_team': ('Name reused by a team', 'اسم مكرر لدى الفريق'),
    'flag_zero': ('Zero people or nets', 'صفر أفراد أو ناموسيات'),
    'flag_one_person': ('One person', 'فرد واحد'),
    'flag_large': ('Very large household', 'منزل كبير جداً'),
    'flag_nets_rule': ('Nets off the rule', 'ناموسيات خارج القاعدة'),
    'flag_under5_high': ('High under-5 share', 'نسبة أطفال عالية'),
    'flag_pregnant_high': ('High pregnant share', 'نسبة حوامل عالية'),
    'flag_no_female': ('No female', 'بلا إناث'),
    'flag_all_female': ('All female', 'كلهم إناث'),
    'flag_identical': ('Identical numbers', 'أرقام متطابقة'),
}


def query(sql, src, tgt):
    """Rows of a read-only query as lists of strings."""
    out = itn.psql(sql, src, tgt, tuples=True, readonly=True)
    return [line.split('\t') for line in out.splitlines() if line]


def num(text):
    try:
        return float(text)
    except (TypeError, ValueError):
        return 0.0


def fmt(value, pct=False):
    if value is None:
        return '–'
    return f'{value:.1%}' if pct else f'{value:,.0f}'


def ratio(a, b):
    return a / b if b else None


def band(r, par):
    if r is None:
        return None
    if par['plan_ratio_low'] <= r <= par['plan_ratio_high']:
        return 'in band'
    if par['plan_ratio_wide_low'] <= r <= par['plan_ratio_wide_high']:
        return 'wide band'
    return 'outside'


def load(src, tgt, phase):
    """Everything the deck shows, read once."""
    d = {'phase': phase}
    d['as_of'] = (query(f"""SELECT  -- the latest good run, as the dashboard's As of chart shows it
        coalesce(to_char(newest_source_at + interval '3 hours', 'YYYY-MM-DD HH24:MI'), '–'),
        to_char(finished_at AT TIME ZONE 'Asia/Aden', 'YYYY-MM-DD HH24:MI')
        FROM "{tgt}".itn_refresh_log WHERE outcome IN ('succeeded', 'no_change')
        ORDER BY run_id DESC LIMIT 1;""", src, tgt) or [['–', '–']])[0]
    d['par'] = {r[0]: num(r[1]) for r in query(f"""SELECT parameter, value FROM "{tgt}".itn_parameter
        WHERE parameter LIKE 'plan_ratio%';""", src, tgt)}
    k = query(f"""SELECT count(*), count(*) FILTER (WHERE coverage_state = 'done'), count(*) FILTER (WHERE finished),
        count(*) FILTER (WHERE coverage_state = 'in progress'), count(*) FILTER (WHERE coverage_state = 'no report'),
        count(*) FILTER (WHERE late_start), count(*) FILTER (WHERE overrunning), count(*) FILTER (WHERE left_behind),
        coalesce(sum(planned_nets), 0), coalesce(sum(nets_given), 0), coalesce(sum(planned_people), 0),
        coalesce(sum(people_reached), 0), coalesce(sum(households), 0), coalesce(sum(remaining_nets), 0),
        bool_and(uploads_open), coalesce(to_char(min(go_live_at) AT TIME ZONE 'Asia/Aden', 'YYYY-MM-DD HH24:MI'), '–')
        FROM "{tgt}".itn_locality_progress WHERE phase = {phase};""", src, tgt)[0]
    keys = ['shares', 'done', 'finished', 'in_progress', 'no_report', 'late_start', 'overrunning', 'left_behind',
            'planned_nets', 'nets_given', 'planned_people', 'people_reached', 'households', 'remaining_nets']
    d['kpi'] = {key: num(v) for key, v in zip(keys, k)}
    d['kpi']['uploads_open'], d['kpi']['go_live'] = k[14] == 't', k[15]
    d['coverage'] = query(f"""SELECT district, coverage_state, count(*) FROM "{tgt}".itn_locality_progress
        WHERE phase = {phase} GROUP BY 1, 2 ORDER BY 1;""", src, tgt)
    d['behind'] = query(f"""SELECT p.supervisor_team, coalesce(min(c.supervisor_name), ''), min(p.district),
        count(*) FILTER (WHERE p.late_start), count(*) FILTER (WHERE p.overrunning),
        count(*) FILTER (WHERE p.left_behind), coalesce(sum(p.remaining_nets) FILTER (WHERE p.late_start OR p.overrunning
        OR p.left_behind), 0)
        FROM "{tgt}".itn_locality_progress p
        LEFT JOIN "{tgt}".itn_assignment_context c ON c.assignment_uid = p.share_key
        WHERE p.phase = {phase} GROUP BY 1
        HAVING count(*) FILTER (WHERE p.late_start OR p.overrunning OR p.left_behind) > 0
        ORDER BY count(*) FILTER (WHERE p.late_start OR p.overrunning OR p.left_behind) DESC, 1 LIMIT 12;""", src, tgt)
    d['quantities'] = query(f"""SELECT district, coalesce(sum(planned_nets), 0), coalesce(sum(nets_given), 0),
        coalesce(sum(planned_nets) FILTER (WHERE coverage_state = 'done'), 0),
        coalesce(sum(nets_given) FILTER (WHERE coverage_state = 'done'), 0),
        coalesce(sum(planned_people) FILTER (WHERE coverage_state = 'done'), 0),
        coalesce(sum(people_reached) FILTER (WHERE coverage_state = 'done'), 0)
        FROM "{tgt}".itn_locality_progress WHERE phase = {phase} GROUP BY 1 ORDER BY 1;""", src, tgt)
    d['teams'] = query(f"""SELECT count(*), count(*) FILTER (WHERE short_people), count(*) FILTER (WHERE short_nets),
        coalesce(sum(greatest(spare_days, 0)), 0), coalesce(sum(least(spare_days, 0)), 0),
        coalesce(sum(people_reached), 0), coalesce(sum(workdays), 0),
        coalesce(percentile_cont(0.5) WITHIN GROUP (ORDER BY pace_against_past), 0),
        coalesce(round(avg(days_left), 1), 0)
        FROM "{tgt}".itn_team_progress WHERE phase = {phase};""", src, tgt)[0]
    d['short'] = query(f"""SELECT supervisor_team, count(*), count(*) FILTER (WHERE short_people),
        coalesce(sum(greatest(spare_days, 0)), 0), coalesce(sum(least(spare_days, 0)), 0),
        coalesce(sum(remaining_people), 0)
        FROM "{tgt}".itn_team_progress WHERE phase = {phase} GROUP BY 1
        ORDER BY sum(least(spare_days, 0)), 1 LIMIT 12;""", src, tgt)
    flags = [f for f in FLAG_LABELS]
    cols = query(f"""SELECT attname FROM pg_attribute WHERE attrelid = '"{tgt}".itn_household_fact'::regclass
        AND attname LIKE 'flag\\_%' AND attnum > 0 AND NOT attisdropped;""", src, tgt)
    flags = [f for f in flags if [f] in cols]
    per_flag = ''.join(f', count(*) FILTER (WHERE {f})' for f in flags)
    counts = query(f"""SELECT count(*){per_flag}
        FROM "{tgt}".itn_household_fact WHERE NOT before_start AND phase = {phase};""", src, tgt)[0]
    d['rows'] = num(counts[0])
    pairs = query(f"""SELECT count(*) FILTER (WHERE likely_duplicate), count(*) FILTER (WHERE possible_duplicate)
        FROM "{tgt}".itn_household_pair WHERE phase = {phase};""", src, tgt)
    d['pairs'] = [num(x) for x in pairs[0]] if pairs else [0, 0]
    d['flags'] = sorted(((f, num(c)) for f, c in zip(flags, counts[1:])), key=lambda x: -x[1])
    return d


class Deck:
    def __init__(self, title, as_of):
        from pptx import Presentation
        from pptx.util import Inches
        self.prs = Presentation()
        self.prs.slide_width, self.prs.slide_height = Inches(13.333), Inches(7.5)
        self.title, self.as_of = title, as_of

    def slide(self, title_en, title_ar):
        from pptx.util import Inches, Pt
        s = self.prs.slides.add_slide(self.prs.slide_layouts[6])
        self.text(s, title_en, Inches(0.5), Inches(0.3), Inches(7.5), Pt(26), bold=True)
        self.text(s, title_ar, Inches(7.8), Inches(0.3), Inches(5.0), Pt(26), bold=True, rtl=True)
        self.text(s, f'{self.title} · as of {self.as_of} (Yemen time) · آخر تحديث', Inches(0.5), Inches(7.0),
                  Inches(12.3), Pt(11), colour=INK_SECONDARY, h=Inches(0.35))
        return s

    @staticmethod
    def text(s, value, x, y, w, size, bold=False, rtl=False, colour=INK, h=None):
        from pptx.dml.color import RGBColor
        from pptx.enum.text import PP_ALIGN
        from pptx.util import Inches
        box = s.shapes.add_textbox(x, y, w, h or Inches(0.6))
        tf = box.text_frame
        tf.word_wrap = True
        for i, line in enumerate(str(value).split('\n')):
            p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
            if rtl:
                p._p.get_or_add_pPr().set('rtl', '1')
                p.alignment = PP_ALIGN.RIGHT
            run = p.add_run()
            run.text = line
            run.font.size, run.font.bold = size, bold
            run.font.color.rgb = RGBColor.from_string(colour)
        return box

    @staticmethod
    def table(s, header, rows, x, y, w, row_h, size=11, swatches=None):
        """A plain table; header cells may hold 'English\\nعربي'. swatches: {(row, col): hex} adds a coloured square."""
        from pptx.dml.color import RGBColor
        from pptx.util import Pt
        shape = s.shapes.add_table(len(rows) + 1, len(header), x, y, w, row_h * (len(rows) + 1))
        t = shape.table
        for r, values in enumerate([header] + rows):
            for c, value in enumerate(values):
                cell = t.cell(r, c)
                cell.text = ''
                tf = cell.text_frame
                for i, line in enumerate(str(value).split('\n')):
                    p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
                    if swatches and (r - 1, c) in swatches and i == 0:
                        mark = p.add_run()
                        mark.text = '■ '
                        mark.font.size = Pt(size)
                        mark.font.color.rgb = RGBColor.from_string(swatches[(r - 1, c)])
                    run = p.add_run()
                    run.text = line
                    run.font.size = Pt(size - 1 if r == 0 else size)
                    run.font.bold = r == 0
                    run.font.color.rgb = RGBColor.from_string(INK if r else 'FFFFFF')
                cell.fill.solid()
                cell.fill.fore_color.rgb = RGBColor.from_string('3A3936' if r == 0 else
                                                                ('F3F2EF' if r % 2 else 'FFFFFF'))
        return t

    @staticmethod
    def bar_chart(s, categories, series, x, y, w, h, stacked=True, legend=True):
        from pptx.chart.data import CategoryChartData
        from pptx.dml.color import RGBColor
        from pptx.enum.chart import XL_CHART_TYPE, XL_LEGEND_POSITION
        from pptx.util import Pt
        data = CategoryChartData()
        data.categories = categories
        for name, values, _ in series:
            data.add_series(name, values)
        kind = XL_CHART_TYPE.BAR_STACKED if stacked else XL_CHART_TYPE.BAR_CLUSTERED
        chart = s.shapes.add_chart(kind, x, y, w, h, data).chart
        chart.font.size = Pt(10)
        chart.font.color.rgb = RGBColor.from_string(INK_SECONDARY)
        chart.has_legend = legend
        if legend:
            chart.legend.position, chart.legend.include_in_layout = XL_LEGEND_POSITION.BOTTOM, False
        plot = chart.plots[0]
        plot.gap_width = 50
        if stacked:
            plot.overlap = 100
        for ser, (_, _, colour) in zip(plot.series, series):
            ser.format.fill.solid()
            ser.format.fill.fore_color.rgb = RGBColor.from_string(colour)
            ser.format.line.color.rgb = RGBColor.from_string(SURFACE)  # the surface gap between segments
            ser.format.line.width = Pt(1.5)
        chart.category_axis.reverse_order = True  # first category on top
        chart.category_axis.format.line.color.rgb = RGBColor.from_string(GRID)
        chart.value_axis.has_major_gridlines = True
        chart.value_axis.major_gridlines.format.line.color.rgb = RGBColor.from_string(GRID)
        chart.value_axis.format.line.fill.background()
        return chart


def build(d, label):
    from pptx.util import Inches, Pt
    k, phase = d['kpi'], d['phase']
    deck = Deck(f'ITN 2026 · phase {phase} · {label}', d['as_of'][1])

    s = deck.prs.slides.add_slide(deck.prs.slide_layouts[6])
    deck.text(s, 'ITN 2026 distribution: daily briefing', Inches(0.8), Inches(2.0), Inches(11.5), Pt(40), bold=True)
    deck.text(s, 'حملة توزيع الناموسيات 2026: الإيجاز اليومي', Inches(0.8), Inches(2.9), Inches(11.5), Pt(36),
              bold=True, rtl=True)
    deck.text(s, f'Phase {phase} / المرحلة {phase} · {label}', Inches(0.8), Inches(4.1), Inches(11.5), Pt(22))
    uploads = 'open' if k['uploads_open'] else f'not open yet (go-live {k["go_live"]})'
    deck.text(s, f'Newest upload {d["as_of"][0]} · refreshed {d["as_of"][1]} (Yemen time) · uploads {uploads}',
              Inches(0.8), Inches(4.8), Inches(11.5), Pt(16), colour=INK_SECONDARY)

    s = deck.slide('Coverage', 'التغطية')
    tiles = [('Villages done', 'قرى منجزة', fmt(ratio(k['done'], k['shares']), True), f'{fmt(k["done"])} of {fmt(k["shares"])}'),
             ('Nets against plan', 'الناموسيات مقابل الخطة', fmt(ratio(k['nets_given'], k['planned_nets']), True),
              f'{fmt(k["nets_given"])} of {fmt(k["planned_nets"])}'),
             ('People against plan', 'الأفراد مقابل الخطة', fmt(ratio(k['people_reached'], k['planned_people']), True),
              f'{fmt(k["people_reached"])} of {fmt(k["planned_people"])}'),
             ('Households reached', 'المنازل', fmt(k['households']), f'{fmt(k["in_progress"])} villages in progress')]
    for i, (en, ar, big, sub) in enumerate(tiles):
        x = Inches(0.5 + i * 3.1)
        deck.text(s, f'{en}\n{ar}', x, Inches(1.1), Inches(3.0), Pt(13), colour=INK_SECONDARY, h=Inches(0.8))
        deck.text(s, big, x, Inches(1.85), Inches(3.0), Pt(34), bold=True)
        deck.text(s, sub, x, Inches(2.6), Inches(3.0), Pt(12), colour=INK_SECONDARY)
    districts = sorted({r[0] for r in d['coverage']})
    counts = {(r[0], r[1]): num(r[2]) for r in d['coverage']}
    states = [(st, c) for st, c in STATE_COLOURS if any(counts.get((di, st)) for di in districts)]
    if districts and states:
        deck.bar_chart(s, districts, [(f'{st} / {STATE_AR[st]}', [counts.get((di, st), 0) for di in districts], c)
                                      for st, c in states], Inches(0.5), Inches(3.1), Inches(7.6), Inches(3.8))
        totals = [[f'{st}\n{STATE_AR[st]}', fmt(sum(counts.get((di, st), 0) for di in districts))] for st, _ in states]
        deck.table(s, ['State\nالحالة', 'Villages\nالقرى'], totals, Inches(8.4), Inches(3.2), Inches(4.4), Inches(0.42),
                   swatches={(i, 0): c for i, (_, c) in enumerate(states)})

    s = deck.slide('Behind plan', 'المتأخرة عن الخطة')
    deck.text(s, f'Late start / لم تبدأ في موعدها: {fmt(k["late_start"])}    ·    Overrunning / تجاوزت نهايتها: '
                 f'{fmt(k["overrunning"])}    ·    Left behind / تُركت قبل إكمالها: {fmt(k["left_behind"])}',
              Inches(0.5), Inches(1.1), Inches(12.3), Pt(16), bold=True)
    if not k['uploads_open']:
        deck.text(s, 'Uploads are not open yet, so nothing counts as late. / لم يبدأ استقبال البيانات بعد.',
                  Inches(0.5), Inches(1.7), Inches(12.3), Pt(14), colour=INK_SECONDARY)
    if d['behind']:
        rows = [[r[0], r[1], r[2], fmt(num(r[3])), fmt(num(r[4])), fmt(num(r[5])), fmt(num(r[6]))] for r in d['behind']]
        deck.table(s, ['Supervisor\nالمشرف', 'Name\nالاسم', 'District\nالمديرية', 'Late start\nلم تبدأ',
                       'Overrunning\nتجاوزت', 'Left behind\nتُركت', 'Remaining nets\nالمتبقي'],
                   rows, Inches(0.5), Inches(2.2), Inches(12.3), Inches(0.32), size=11)

    s = deck.slide('Quantities against plan', 'الكميات مقابل الخطة')
    deck.text(s, 'Given against the whole plan shows progress; on villages reported done it checks plausibility '
                 f'(bands {d["par"].get("plan_ratio_low", 0):.0%}–{d["par"].get("plan_ratio_high", 0):.0%}, wide '
                 f'{d["par"].get("plan_ratio_wide_low", 0):.0%}–{d["par"].get("plan_ratio_wide_high", 0):.0%}).',
              Inches(0.5), Inches(1.05), Inches(12.3), Pt(12), colour=INK_SECONDARY)
    rows, swatches = [], {}
    for i, r in enumerate(d['quantities'][:14]):
        plan, given, plan_done, given_done, people_plan_done, people_done = (num(x) for x in r[1:])
        rn, rp = ratio(given_done, plan_done), ratio(people_done, people_plan_done)
        b = band(rn, d['par'])
        if b:
            swatches[(i, 5)] = BAND[b][0]
        rows.append([r[0], fmt(plan), fmt(given), fmt(ratio(given, plan), True), fmt(rn, True),
                     f'{b} / {BAND[b][1]}' if b else '–', fmt(rp, True)])
    if rows:
        deck.table(s, ['District\nالمديرية', 'Planned nets\nالناموسيات المخططة', 'Given\nالموزعة',
                       'Of plan\nمن الخطة', 'Done villages: nets\nالقرى المنجزة: الناموسيات', 'Band\nالنطاق',
                       'Done villages: people\nالقرى المنجزة: الأفراد'],
                   rows, Inches(0.5), Inches(1.6), Inches(12.3), Inches(0.31), size=10, swatches=swatches)

    s = deck.slide('Team pace and forecast', 'وتيرة الفرق والتوقع')
    t = [num(x) for x in d['teams']]
    deck.text(s, f'Teams short of days / فرق لن تكمل: {fmt(t[1])} of {fmt(t[0])} (by nets: {fmt(t[2])})    ·    '
                 f'spare days {t[3]:,.1f} · short days {t[4]:,.1f}    ·    people per team-day {fmt(ratio(t[5], t[6]))}'
                 f' · median pace against past pace {t[7]:.2f} · average days left {t[8]:.1f}',
              Inches(0.5), Inches(1.05), Inches(12.3), Pt(14), bold=True, h=Inches(0.9))
    if d['short']:
        rows = [[r[0], fmt(num(r[1])), fmt(num(r[2])), f'{num(r[3]):.1f}', f'{num(r[4]):.1f}', fmt(num(r[5]))]
                for r in d['short']]
        deck.table(s, ['Supervisor\nالمشرف', 'Teams\nالفرق', 'Short\nلن تكمل', 'Spare days\nأيام فائضة',
                       'Short days\nأيام ناقصة', 'Remaining people\nالأفراد المتبقون'],
                   rows, Inches(0.5), Inches(2.2), Inches(12.3), Inches(0.32), size=11)

    s = deck.slide('Household checks', 'فحوصات المنازل')
    flagged = [(f, c) for f, c in d['flags'] if c > 0][:14]
    deck.text(s, f'Counted household rows / المنازل المحسوبة: {fmt(d["rows"])}. Likely duplicate pairs / أزواج محتملة '
                 f'التكرار: {fmt(d["pairs"][0])}, possible: {fmt(d["pairs"][1])}. Each check lists rows to look at, not '
                 'errors; the dashboard and workbooks list them.', Inches(0.5), Inches(1.05), Inches(12.3), Pt(13),
              colour=INK_SECONDARY)
    if flagged:
        names = [FLAG_LABELS[f][0] for f, _ in flagged]
        deck.bar_chart(s, names, [('Rows', [c for _, c in flagged], STATE_COLOURS[0][1])], Inches(0.5), Inches(1.6),
                       Inches(7.2), Inches(5.3), stacked=False, legend=False)
        deck.table(s, ['Check\nالفحص', 'Rows\nالمنازل', 'Share\nالنسبة'],
                   [[f'{FLAG_LABELS[f][0]}\n{FLAG_LABELS[f][1]}', fmt(c), fmt(ratio(c, d['rows']), True)]
                    for f, c in flagged[:9]], Inches(8.0), Inches(1.6), Inches(4.8), Inches(0.5), size=10)
    return deck


def briefing(src, tgt, phase, out_dir, label):
    """Write the deck for one phase (default: the latest phase with counted visits, else phase 1)."""
    try:
        import pptx  # noqa: F401
    except ImportError:
        raise SystemExit('briefing needs python-pptx: pip install python-pptx')
    if not phase:
        found = query(f'SELECT max(phase) FROM "{tgt}".itn_visit_fact WHERE NOT before_start;', src, tgt)
        phase = int(found[0][0]) if found and found[0][0] else 1
    d = load(src, tgt, phase)
    deck = build(d, label)
    out_dir = Path(out_dir) if out_dir else ((itn.DRIVE / 'itns-2026-outputs' / 'briefing') if itn.DRIVE.exists()
                                             else (Path.home() / 'itn_outputs' / 'briefing'))
    out_dir.mkdir(parents=True, exist_ok=True)
    stamp = d['as_of'][1].replace(' ', '_').replace(':', '')
    path = out_dir / f'itn_briefing_{tgt}_phase{phase}_{stamp}.pptx'
    deck.prs.save(path)
    print(f'{path}: {len(deck.prs.slides)} slides')
    soffice = shutil.which('soffice') or shutil.which('libreoffice')
    if soffice:
        subprocess.run([soffice, '--headless', '--convert-to', 'pdf', '--outdir', str(out_dir), str(path)],
                       check=False, capture_output=True)
        print(f'{path.with_suffix(".pdf")} (PDF)')
    else:
        print('No LibreOffice here: open the deck in PowerPoint and save it as PDF.')
    return path
