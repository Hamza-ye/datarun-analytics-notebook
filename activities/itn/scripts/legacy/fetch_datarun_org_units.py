"""Fetch DataRun's org units (the maintained location master) from the analytics database, read-only.

Writes <EXTRACTED_ROOT>/datarun_org_unit_<DATE>/org_unit.tsv with lineage columns and appends a row to
<EXTRACTED_ROOT>/manifest_db.tsv. The legacy system database's location lists are static copies and are
not a substitute for this list.

Usage: python fetch_datarun_org_units.py <EXTRACTED_ROOT> <YYYY-MM-DD>
"""
import csv
import io
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from legacy_tsv import append_manifest, write_dataset  # noqa: E402

ROOT, DATE = sys.argv[1], sys.argv[2]
SQL = ("COPY (SELECT o.uid AS org_unit_uid, o.code AS org_unit_code, o.name AS org_unit_name, o.level AS org_unit_level, "
       "p.uid AS parent_uid, p.code AS parent_code, p.name AS parent_name "
       "FROM public.org_unit o LEFT JOIN public.org_unit p ON p.id = o.parent_id ORDER BY o.code, o.uid) "
       "TO STDOUT WITH (FORMAT csv, HEADER)")
cmd = ['ssh', '-o', 'BatchMode=yes', 'nmcp@postgresql.lab',
       f'sudo -u postgres psql -d datarun_meta -q -c "SET default_transaction_read_only = on" -c "{SQL}"']
out = subprocess.run(cmd, check=True, capture_output=True).stdout.decode('utf-8')
reader = csv.reader(io.StringIO(out, newline=''))
header = next(reader)
rel = f'datarun_org_unit_{DATE}/org_unit.tsv'
src_file = f'datarun_meta (analytics DB) public.org_unit, fetched {DATE}'
n, kept, dropped = write_dataset(reader, header, os.path.join(ROOT, rel), src_file, 'public.org_unit')
append_manifest(os.path.join(ROOT, 'manifest_db.tsv'), {
    'dataset_path': rel, 'src_file': 'datarun_meta (analytics DB) public.org_unit', 'src_object': 'public.org_unit',
    'src_snapshot': f'fetched {DATE}', 'campaign': 'all', 'system': 'datarun', 'grain': 'org unit', 'rows': n,
    'columns': kept, 'dropped_empty_columns': ','.join(dropped), 'personal_data': 'no',
    'notes': 'all DataRun org units with their parent; the maintained location master (owner)',
})
print(rel, n, 'rows')
