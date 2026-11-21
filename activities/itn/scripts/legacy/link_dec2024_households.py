"""Link every Dec 2024 post-review row to its raw Mongo household item and to the Access snapshot row.

Inputs are the cleaned extracts under ROOT. Rules, applied in order to each review row:
  1. id: review `_id` = Mongo item `_id`
  2. submission + card number: same submission (review `_id.$oid` = item `_parent_oid`) and the same card
     number (Mongo `householdNumber`, else `householdHeadSerialNumber`), among items not linked by rule 1,
     when exactly one item matches
  3. submission + name + counts: same submission, same household name, population and nets, among items
     still unlinked, when exactly one item matches each way
  4. access only: review `_id` = Access SubmissionTeamHouseData `id` with no Mongo item
Rows left unlinked keep their review flags (recovered, re-sent, late upload, no household) for the reader.

Writes ROOT/relations/dec2024_review_to_raw_links.tsv (one row per review row) and
ROOT/relations/dec2024_mongo_items_not_in_review.tsv. Records links only; nothing is corrected.

Requires duckdb. Usage: python link_dec2024_households.py <ROOT>
"""
import os
import re
import sys

import duckdb

ROOT = sys.argv[1]
con = duckdb.connect()


def t(path):
    return (f"read_csv('{os.path.join(ROOT, path)}', delim='\t', header=true, quote='', escape='', "
            "all_varchar=true, strict_mode=false, null_padding=true)")

def reviewer_delete_column(path):
    """The review file's one delete column besides `deleted`. It is named after a reviewer, so it is found by pattern."""
    with open(os.path.join(ROOT, path), encoding='utf-8') as f:
        header = f.readline().rstrip('\n').split('\t')
    hits = [c for c in header if c != 'deleted' and re.fullmatch(r'.+[._]deleted', c)]
    assert len(hits) == 1, (path, hits)
    return '"' + hits[0] + '"'


CATEGORY = {
    '1': "CASE WHEN \"Lost_and_found\" = '1' THEN 'recovered (Lost_and_found)' END",
    '2': "CASE WHEN coalesce(assignment, '') = '' THEN 're-sent 2025-02-21 (no assignment)' "
         "WHEN data_source_id = 'new_sent_to_server' THEN 're-sent (new_sent_to_server)' END",
    '3': "CASE WHEN source IN ('3', '4') THEN 'late upload (source ' || source || ')' END",
}
FILES = {
    '1': 'xlsx/datarun_v1_review_data_phase1_final/data_phase1.tsv',
    '2': 'xlsx/datarun_v1_review_data_phase2_final/data_phase2.tsv',
    '3': 'xlsx/datarun_v1_review_data_phase3_final/phase3_data.tsv',
}
REMOVAL = {
    '1': "deleted = '1'",
    '2': f"deleted = '1' OR {reviewer_delete_column(FILES['2'])} = '1' OR suggested_removal = '1'",
    '3': f"deleted = '1' OR {reviewer_delete_column(FILES['3'])} IS NOT NULL",
}
ACTIVITY = {'1': 'lNfYSY0wNFA', '2': 'RHl5bdmYXVr', '3': 'fKKNnWExj5l'}

con.sql(f"""CREATE TABLE subs AS SELECT _id AS oid, coalesce(activity, "formData._activity") AS activity
            FROM {t('datarun_v1_mongo/Tcf3Ks9ZRpB__submissions.tsv')}""")
con.sql(f"""CREATE TABLE items AS SELECT i._src_row AS mongo_row, i._parent_oid AS oid, i._id AS item_id,
                   coalesce(i.householdNumber, i.householdHeadSerialNumber) AS card, i.householdName AS hname,
                   coalesce(i.population, i.totalPopulation) AS population, coalesce(i.itns, i.mosquitoNetsReceived) AS itns, s.activity
            FROM {t('datarun_v1_mongo/Tcf3Ks9ZRpB__repeat_items.tsv')} i LEFT JOIN subs s ON s.oid = i._parent_oid""")
con.sql(f"CREATE TABLE access AS SELECT _src_row AS access_row, id FROM {t('ITNSDEC2024/SubmissionTeamHouseData.tsv')}")

parts = []
for ph, path in FILES.items():
    con.sql(f"""CREATE OR REPLACE TABLE rv AS SELECT _src_file, _src_object, _src_row, _id, "_id.$oid" AS oid,
                   householdHeadSerialNumber AS card, householdName AS hname, population, itns,
                   coalesce({REMOVAL[ph]}, false) AS removed, {CATEGORY[ph]} AS category
                FROM {t(path)}""")
    con.sql(f"""CREATE OR REPLACE TABLE r1 AS SELECT r._src_row, i.mongo_row, i.item_id FROM rv r
                JOIN items i ON i.item_id = r._id AND i.activity = '{ACTIVITY[ph]}'""")
    con.sql(f"""CREATE OR REPLACE TABLE r2 AS
                WITH free AS (SELECT * FROM items WHERE activity = '{ACTIVITY[ph]}' AND item_id NOT IN (SELECT item_id FROM r1)),
                     cand AS (SELECT r._src_row, f.mongo_row, f.item_id FROM rv r JOIN free f ON f.oid = r.oid AND f.card = r.card
                              WHERE r._src_row NOT IN (SELECT _src_row FROM r1))
                SELECT * FROM cand WHERE _src_row IN (SELECT _src_row FROM cand GROUP BY 1 HAVING count(*) = 1)
                  AND item_id IN (SELECT item_id FROM cand GROUP BY 1 HAVING count(*) = 1)""")
    con.sql(f"""CREATE OR REPLACE TABLE r3 AS
                WITH free AS (SELECT * FROM items WHERE activity = '{ACTIVITY[ph]}'
                              AND item_id NOT IN (SELECT item_id FROM r1) AND item_id NOT IN (SELECT item_id FROM r2)),
                     cand AS (SELECT r._src_row, f.mongo_row, f.item_id FROM rv r JOIN free f
                              ON f.oid = r.oid AND f.hname = r.hname AND f.population = r.population AND f.itns = r.itns
                              WHERE r._src_row NOT IN (SELECT _src_row FROM r1) AND r._src_row NOT IN (SELECT _src_row FROM r2))
                SELECT * FROM cand WHERE _src_row IN (SELECT _src_row FROM cand GROUP BY 1 HAVING count(*) = 1)
                  AND item_id IN (SELECT item_id FROM cand GROUP BY 1 HAVING count(*) = 1)""")
    con.sql(f"""CREATE OR REPLACE TABLE links_{ph} AS
                SELECT r._src_file AS review_src_file, r._src_object AS review_src_object, r._src_row AS review_src_row,
                       '{ph}' AS phase, r._id AS review_row_id, r.oid AS submission_oid,
                       CASE WHEN a.item_id IS NOT NULL THEN 'id' WHEN b.item_id IS NOT NULL THEN 'submission+card'
                            WHEN c.item_id IS NOT NULL THEN 'submission+name+counts'
                            WHEN x.id IS NOT NULL THEN 'access only' WHEN r._id IS NULL THEN 'no household row' ELSE 'unlinked' END AS link_rule,
                       coalesce(a.mongo_row, b.mongo_row, c.mongo_row) AS mongo_src_row, coalesce(a.item_id, b.item_id, c.item_id) AS mongo_item_id,
                       x.access_row AS access_src_row, CASE WHEN r.removed THEN 'yes' ELSE 'no' END AS removed_by_review,
                       r.category AS review_category
                FROM rv r LEFT JOIN r1 a USING (_src_row) LEFT JOIN r2 b USING (_src_row) LEFT JOIN r3 c USING (_src_row)
                LEFT JOIN access x ON x.id = r._id""")
    parts.append(f'links_{ph}')

con.sql('CREATE TABLE links AS ' + ' UNION ALL '.join(f'SELECT * FROM {p}' for p in parts))
os.makedirs(os.path.join(ROOT, 'relations'), exist_ok=True)
con.sql(f"COPY (SELECT * FROM links ORDER BY phase, review_src_row::INT) TO '{os.path.join(ROOT, 'relations', 'dec2024_review_to_raw_links.tsv')}' (DELIMITER '\t', HEADER)")
con.sql(f"""COPY (SELECT i.mongo_row AS mongo_src_row, i.item_id, i.oid AS submission_oid, i.card,
                  CASE i.activity WHEN 'lNfYSY0wNFA' THEN '1' WHEN 'RHl5bdmYXVr' THEN '2' WHEN 'fKKNnWExj5l' THEN '3' END AS phase,
                  EXISTS (SELECT 1 FROM links l WHERE l.submission_oid = i.oid) AS submission_in_review
           FROM items i WHERE i.item_id NOT IN (SELECT mongo_item_id FROM links WHERE mongo_item_id IS NOT NULL)
           ORDER BY phase, i.mongo_row) TO '{os.path.join(ROOT, 'relations', 'dec2024_mongo_items_not_in_review.tsv')}' (DELIMITER '\t', HEADER)""")

print('review rows by phase and link rule (removed / kept):')
for r in con.sql("""SELECT phase, link_rule, count(*) FILTER (WHERE removed_by_review = 'no') kept, count(*) FILTER (WHERE removed_by_review = 'yes') removed
                    FROM links GROUP BY ALL ORDER BY 1, 2""").fetchall():
    print('  ', r)
print('unlinked rows by review category:')
for r in con.sql("SELECT phase, coalesce(review_category, '(none)'), removed_by_review, count(*) FROM links WHERE link_rule = 'unlinked' GROUP BY ALL ORDER BY 1, 4 DESC").fetchall():
    print('  ', r)
print('Mongo items not in review, by phase (submission in review / not):')
for r in con.sql(f"""SELECT phase, submission_in_review, count(*) FROM read_csv('{os.path.join(ROOT, 'relations', 'dec2024_mongo_items_not_in_review.tsv')}', delim='\t', header=true, all_varchar=true)
                     GROUP BY ALL ORDER BY 1, 2""").fetchall():
    print('  ', r)
