"""Extract the DataRun v1 MongoDB exports (Dec 2024 ITN campaign) into cleaned TSVs.

Reads the JSON-array exports read-only and writes, per form, one table of submissions (document-level
values flattened to dotted paths) and one table of repeat items (all repeat arrays of that form, with
the array path in `_repeat_path`). The pre-loaded household lists and the template versions get their
own tables. Lineage follows legacy_tsv: `_src_file`, `_src_object`, `_src_row` (document ordinal in
the file, `document:item` for repeat items). Values are copied unchanged ({"$date"}/{"$oid"} unwrapped,
scalar lists kept as JSON); columns empty in every row are dropped and listed in the manifest.

The per-phase files are reshaped copies of the full export (renamed paths and fields), so only the
full export is extracted.

Requires ijson. Usage: python extract_mongo_exports.py <EXPORT_DIR> <ROOT>
"""
import json
import os
import re
import sys
from collections import defaultdict

import ijson

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from legacy_tsv import append_manifest, clean, unique_header  # noqa: E402

EXPORT_DIR, ROOT = sys.argv[1], sys.argv[2]
OUT = os.path.join(ROOT, 'datarun_v1_mongo')
MANIFEST = os.path.join(ROOT, 'manifest_db.tsv')
SRC_PREFIX = 'datarun-v1-data-exports/exports-after-itns-campaign/'
PERSONAL = re.compile(r'(householdname|houseowner|username|userinfo|phonenumber|createdby|lastmodifiedby|name$)', re.I)


def unwrap(value):
    if isinstance(value, dict) and len(value) == 1:
        (k, v), = value.items()
        if k in ('$date', '$oid', '$numberLong', '$numberDecimal'):
            return v
    return value


def flatten(obj, prefix='', scalars=None, arrays=None):
    """Split a document into scalar dotted paths and repeat arrays (lists of dicts)."""
    scalars = {} if scalars is None else scalars
    arrays = [] if arrays is None else arrays
    obj = unwrap(obj)
    if isinstance(obj, dict):
        for k, v in obj.items():
            flatten(v, f'{prefix}.{k}' if prefix else k, scalars, arrays)
    elif isinstance(obj, list) and obj and all(isinstance(x, dict) for x in obj):
        arrays.append((prefix, obj))
    elif isinstance(obj, list):
        scalars[prefix] = json.dumps(obj, ensure_ascii=False)
    else:
        scalars[prefix] = obj
    return scalars, arrays


class Table:
    def __init__(self, name, src_file, src_object, meta):
        self.name, self.src_file, self.src_object, self.meta = name, src_file, src_object, meta
        self.columns, self.index, self.nonempty, self.rows = [], {}, [], 0
        os.makedirs(OUT, exist_ok=True)
        self.tmp = open(os.path.join(OUT, name + '.tsv.part'), 'w', encoding='utf-8', newline='')

    def add(self, src_row, values):
        cells = {}
        for k, v in values.items():
            if k not in self.index:
                self.index[k] = len(self.columns)
                self.columns.append(k)
                self.nonempty.append(False)
            text = clean(v)
            if text:
                self.nonempty[self.index[k]] = True
            cells[self.index[k]] = text
        line = [cells.get(i, '') for i in range(len(self.columns))]
        self.tmp.write(str(src_row) + '\t' + '\t'.join(line) + '\n')
        self.rows += 1

    def close(self):
        self.tmp.close()
        header = unique_header(self.columns)
        keep = [i for i, f in enumerate(self.nonempty) if f]
        dropped = [header[i] for i, f in enumerate(self.nonempty) if not f]
        part, final = os.path.join(OUT, self.name + '.tsv.part'), os.path.join(OUT, self.name + '.tsv')
        with open(part, encoding='utf-8', newline='') as src, open(final, 'w', encoding='utf-8', newline='') as out:
            out.write('\t'.join(['_src_file', '_src_object', '_src_row'] + [header[i] for i in keep]) + '\n')
            for line in src:
                parts = line.rstrip('\n').split('\t')
                values = parts[1:] + [''] * (len(header) - len(parts) + 1)
                out.write('\t'.join([self.src_file, self.src_object, parts[0]] + [values[i] for i in keep]) + '\n')
        os.remove(part)
        campaign, system, grain, notes = self.meta
        append_manifest(MANIFEST, {
            'dataset_path': os.path.relpath(final, ROOT), 'src_file': self.src_file, 'src_object': self.src_object,
            'src_snapshot': 'export file dates 2025-02-17..2025-09-26; folder README: may have been changed manually',
            'campaign': campaign, 'system': system, 'grain': grain, 'rows': self.rows, 'columns': len(keep),
            'dropped_empty_columns': ','.join(dropped),
            'personal_data': 'yes' if any(PERSONAL.search(header[i]) for i in keep) else 'no', 'notes': notes})
        print(f'{self.name}: {self.rows} rows, {len(keep)} columns', flush=True)


def extract_submissions(filename):
    src_file = SRC_PREFIX + filename
    tables = {}
    with open(os.path.join(EXPORT_DIR, filename), 'rb') as fh:
        for n, doc in enumerate(ijson.items(fh, 'item'), start=1):
            form = doc.get('form') or 'no_form'
            scalars, arrays = flatten(doc)
            key = (form, 'submissions')
            if key not in tables:
                tables[key] = Table(f'{form}__submissions', src_file, f'form {form}',
                                    ('Dec 2024 (DataRun v1)', 'datarun_v1 mongo', 'submission document',
                                     'one row per Mongo document; formData flattened to dotted paths; repeat arrays in the items table'))
            tables[key].add(n, scalars)
            for path, items in arrays:
                key = (form, 'items')
                if key not in tables:
                    tables[key] = Table(f'{form}__repeat_items', src_file, f'form {form} repeat items',
                                        ('Dec 2024 (DataRun v1)', 'datarun_v1 mongo', 'repeat item (e.g. household)',
                                         '_parent_oid = submission _id.$oid; _repeat_path differs between form versions'))
                for i, item in enumerate(items, start=1):
                    values = {'_parent_oid': unwrap(doc.get('_id')), '_parent_uid': doc.get('uid'), '_repeat_path': path}
                    values.update(flatten(item)[0])
                    tables[key].add(f'{n}:{i}', values)
    for t in tables.values():
        t.close()


def extract_preloaded(filename):
    src_file = SRC_PREFIX + filename
    docs = Table('preloaded_household_lists__documents', src_file, 'document',
                 ('Dec 2024 (DataRun v1)', 'datarun_v1 mongo', 'household list document (one per org unit)',
                  'resourceId = org unit uid; metadataSchema yHRk5tsCEK4'))
    items = Table('preloaded_household_lists__households', src_file, 'formData.households',
                  ('Dec 2024 (DataRun v1)', 'datarun_v1 mongo', 'pre-loaded household (v1 reference list)',
                   '_parent_oid = list document; _resource_id = org unit uid'))
    with open(os.path.join(EXPORT_DIR, filename), 'rb') as fh:
        for n, doc in enumerate(ijson.items(fh, 'item'), start=1):
            scalars, arrays = flatten(doc)
            docs.add(n, scalars)
            for path, rows in arrays:
                for i, item in enumerate(rows, start=1):
                    values = {'_parent_oid': unwrap(doc.get('_id')), '_resource_id': doc.get('resourceId'), '_repeat_path': path}
                    values.update(flatten(item)[0])
                    items.add(f'{n}:{i}', values)
    docs.close()
    items.close()


def extract_templates(filename):
    src_file = SRC_PREFIX + filename
    fields = Table('template_versions__fields', src_file, 'fields and sections',
                   ('Dec 2024 (DataRun v1)', 'datarun_v1 mongo', 'template version element',
                    'one row per field or section of each template version'))
    with open(os.path.join(EXPORT_DIR, filename), 'rb') as fh:
        for n, doc in enumerate(ijson.items(fh, 'item'), start=1):
            head = {'_template_uid': doc.get('templateUid'), '_version_uid': doc.get('uid'), '_version_number': doc.get('versionNumber')}
            for kind in ('fields', 'sections'):
                for i, el in enumerate(doc.get(kind) or [], start=1):
                    values = dict(head, _element_kind=kind)
                    values.update(flatten(el)[0])
                    fields.add(f'{n}:{kind}:{i}', values)
    fields.close()


if __name__ == '__main__':
    extract_submissions('dRunMongoDb.data_form_submission_full.json')
    extract_preloaded('itns_pre_loaded_houses_metadata_submission_.json')
    extract_templates('dRunMongoDb.data_template_version_to_prod.json')
