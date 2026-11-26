"""Roadmap A8, step L1: match every DataRun list entry to the load-file row it came from, and that row to its reviewed
past household.

DataRun's reference loader derives an entry's uid from its row's source key (data-run-api
scripts/reference/extract-households.py, `stable_uid`): a planning workbook row's `house_uuid`, or a conformed history
row's `_src_file|_src_object|_src_row` (extract-history-households.py). The loads used the Hajjah and the Amran and
Hajjah planning workbooks, the Mar 2024 teamhouses sheet and the conformed histories (data-run-api/.review/itn-2026/,
2026-11-23 and 2026-11-24). This script computes the uid of every row of those sources and matches the entries.

Writes <OUT>/as_built_entries.tsv, one row per DataRun entry: its locality and load day, the source row it matches, the
locality code that row gives, and the reviewed past household's campaign and review flag. It reads no names. Prints the
counts per load and source.

Usage: python list_as_built.py <LEGACY_ROOT> <ENTRIES_TSV> <LOADER_PY> <OUT_DIR>
  <LEGACY_ROOT>  itns-campaign-legacy-dbs on the drive, holding extracted/ and history/
  <ENTRIES_TSV>  DataRun's pre-campaign entries on ITNS2026 localities, exported read-only, tab-separated without a header:
                 uid, locality code, load day, created_by
  <LOADER_PY>    data-run-api scripts/reference/extract-households.py; its stable_uid is used as is
"""
import csv
import importlib.util
import sys
from collections import Counter, defaultdict
from pathlib import Path

WORKBOOKS = {  # source: (planning workbook folder under extracted/xlsx/, sheet, locality code columns, history campaign)
    'plan_hajjah_2023': ('ملف التخطيط لحجة 2026 بيانات 2023', 'على مستوى المنزل', ('ppcc', 'ucode'), 'dec2023'),
    'plan_amran_hajjah': ('ملف التخطيط عمران حجة 2026', 'على مستوى المنزل', ('ppcc', 'ucode'), 'oct2022'),
    'teamhouses_mar2024': ('ملف التخطيط حملة حجة الحديدة تعزز مارس 2024', 'teamhouses', ('ppcupdated', 'ppcc'), 'mar2024'),
}
HISTORIES = ('dec2021', 'dec2023', 'mar2024', 'dec2024')
# The Amran and Hajjah workbook copies the Oct 2022 campaign's reviewed household sheet (itn018). Until that campaign is
# conformed into history/, its review flag (`excluded = 1`, owner 2026-11-26) is read from the extract.
REVIEW_EXTRACTS = {'oct2022': ('ملف متابعة حملة الناموسيات حجة، وعمران، اكتوبر 2022', 'على مستوى المنزل', 'excluded = 1')}
OUT_COLUMNS = ['uid', 'locality_code', 'loaded', 'source', 'source_row', 'source_codes', 'code_matches',
               'history_campaign', 'history_phase', 'history_row', 'removed_by_review']


def tsv(path):
    with open(path, encoding='utf-8') as f:
        yield from csv.DictReader(f, delimiter='\t')


def text(value):
    return (value or '').strip()


def main(root, entries_path, loader_path, out_dir):
    csv.field_size_limit(sys.maxsize)
    root, out_dir = Path(root), Path(out_dir)
    spec = importlib.util.spec_from_file_location('datarun_loader', loader_path)
    loader = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(loader)

    history_by_key = {}  # (campaign, lower-case household key) -> history row reference, for workbook rows

    def remember(key, ref):  # a household the review kept in any copy counts as kept
        old = history_by_key.get(key)
        if old is None or (old[3] == 'yes' and ref[3] == 'no'):
            history_by_key[key] = ref

    by_uid = defaultdict(list)  # uid -> source rows that give it
    for campaign, (folder, sheet, flag) in REVIEW_EXTRACTS.items():
        for r in tsv(root / 'extracted' / 'xlsx' / folder / f'{sheet}.tsv'):
            key = text(r.get('house_uuid')).lower()
            if key:
                remember((campaign, key), (campaign, '', f"row {text(r.get('_src_row'))}",
                                           'yes' if text(r.get(flag)) == '1' else 'no'))
    for campaign in HISTORIES:
        for n, r in enumerate(tsv(root / 'history' / campaign / 'households.tsv'), start=1):
            ref = (campaign, text(r.get('phase')), n, text(r.get('removed_by_review')))
            for k in (text(r.get('household_row_id')).lower(), text(r.get('raw_item_id')).lower()):
                if k:
                    remember((campaign, k), ref)
            key = '|'.join(text(r.get(c)) for c in ('_src_file', '_src_object', '_src_row'))
            by_uid[loader.stable_uid(key)].append(
                (f'history_{campaign}', f'row {n}', (text(r.get('org_unit_code')),), ref))
    for source, (folder, sheet, code_columns, campaign) in WORKBOOKS.items():
        path = root / 'extracted' / 'xlsx' / folder / f'{sheet}.tsv'
        for r in tsv(path):
            key = text(r.get('house_uuid'))
            if not key:
                continue
            ref = history_by_key.get((campaign, key.lower())) if campaign else None
            by_uid[loader.stable_uid(key)].append(
                (source, f"row {text(r.get('_src_row'))}", tuple(text(r.get(c)) for c in code_columns), ref))

    rows, counts, unmatched = [], Counter(), Counter()
    with open(entries_path, encoding='utf-8') as f:
        for line in f:
            parts = line.rstrip('\n').split('\t')
            if len(parts) != 4:
                counts[('malformed line', '', '')] += 1
                continue
            uid, code, loaded, _ = parts
            found = by_uid.get(uid, [])
            if not found:
                unmatched[(loaded, code[:4])] += 1
                rows.append([uid, code, loaded, '', '', '', '', '', '', '', ''])
                counts[(loaded, 'unmatched', '')] += 1
                continue
            source, source_row, codes, ref = found[0]
            matches = 'yes' if code in codes else 'no'
            review = ref[3] if ref else 'no history'
            counts[(loaded, source + (' (several rows)' if len(found) > 1 else ''), f'code {matches}, {review}')] += 1
            rows.append([uid, code, loaded, source, source_row, ' '.join(c for c in codes if c), matches,
                         *(ref[:3] if ref else ('', '', '')), ref[3] if ref else ''])
    out_dir.mkdir(parents=True, exist_ok=True)
    with open(out_dir / 'as_built_entries.tsv', 'w', encoding='utf-8', newline='') as f:
        w = csv.writer(f, delimiter='\t', lineterminator='\n')
        w.writerow(OUT_COLUMNS)
        w.writerows(rows)
    print(f'{out_dir / "as_built_entries.tsv"}: {len(rows)} entries')
    print('load day | source | locality code as the source gives it, review flag: entries')
    for (loaded, source, detail), n in sorted(counts.items()):
        print(f'  {loaded} | {source} | {detail}: {n}')
    if unmatched:
        print('unmatched, by load day and district code (top 15):',
              ', '.join(f'{d} {c}: {n}' for (d, c), n in unmatched.most_common(15)))


if __name__ == '__main__':
    main(*sys.argv[1:5])
