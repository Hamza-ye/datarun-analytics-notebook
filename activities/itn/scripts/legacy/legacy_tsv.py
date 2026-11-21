"""Shared writer for cleaned legacy ITN extracts.

Each dataset is written as one UTF-8 TSV with a header row and three lineage
columns first:

- `_src_file`: the source file as named in the manifest
- `_src_object`: the source table or sheet
- `_src_row`: the 1-based row ordinal in that object (the sheet row number for Excel)

Cleaning is limited to transport: tabs, carriage returns and newlines inside
values become a single space, values are trimmed, nulls become empty, and
columns that are empty in every row are dropped (and listed in the manifest).
Values are never recoded, deduplicated or filtered.
"""
import csv
import os
import re

MANIFEST_COLUMNS = [
    'dataset_path', 'src_file', 'src_object', 'src_snapshot', 'campaign', 'system', 'grain',
    'rows', 'columns', 'dropped_empty_columns', 'personal_data', 'notes',
]

_ws = re.compile(r'[\t\r\n]+')


def clean(value):
    if value is None:
        return ''
    text = value if isinstance(value, str) else str(value)
    return _ws.sub(' ', text).strip()


def unique_header(names):
    seen, out = {}, []
    for i, name in enumerate(names, start=1):
        base = clean(name) or f'col_{i}'
        n = seen.get(base, 0) + 1
        seen[base] = n
        out.append(base if n == 1 else f'{base}__{n}')
    return out


def write_dataset(rows, header, out_path, src_file, src_object, first_row=1, row_numbers=None):
    """rows: iterable of sequences aligned with header; returns (n_rows, kept_columns, dropped_columns).

    Streams in two passes through a temporary file next to out_path, so large
    tables do not need to fit in memory. row_numbers, when given, is an
    iterable of source row numbers aligned with rows (e.g. Excel row numbers);
    otherwise rows are numbered from first_row.
    """
    header = unique_header(header)
    width = len(header)
    nonempty = [False] * width
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    tmp = out_path + '.part'
    numbers = iter(row_numbers) if row_numbers is not None else None
    n = 0
    with open(tmp, 'w', encoding='utf-8', newline='') as f:
        for row in rows:
            values = [clean(v) for v in row]
            if len(values) > width:
                nonempty += [False] * (len(values) - width)
                width = len(values)
            for i, v in enumerate(values):
                if v:
                    nonempty[i] = True
            src_row = next(numbers) if numbers is not None else first_row + n
            f.write(str(src_row) + '\t' + '\t'.join(values) + '\n')
            n += 1
    header += [f'col_{i + 1}' for i in range(len(header), width)]
    keep = [i for i, flag in enumerate(nonempty) if flag]
    dropped = [header[i] for i, flag in enumerate(nonempty) if not flag]
    with open(tmp, encoding='utf-8', newline='') as src, open(out_path, 'w', encoding='utf-8', newline='') as f:
        f.write('\t'.join(['_src_file', '_src_object', '_src_row'] + [header[i] for i in keep]) + '\n')
        for line in src:
            parts = line.rstrip('\n').split('\t')
            src_row, values = parts[0], parts[1:]
            values += [''] * (width - len(values))
            f.write('\t'.join([src_file, src_object, src_row] + [values[i] for i in keep]) + '\n')
    os.remove(tmp)
    return n, len(keep), dropped


def append_manifest(manifest_path, entry):
    new = not os.path.exists(manifest_path)
    with open(manifest_path, 'a', encoding='utf-8', newline='') as f:
        w = csv.writer(f, delimiter='\t', lineterminator='\n')
        if new:
            w.writerow(MANIFEST_COLUMNS)
        w.writerow([clean(entry.get(c, '')) for c in MANIFEST_COLUMNS])
