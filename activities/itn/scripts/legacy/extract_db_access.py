"""Extract selected legacy ITN tables from the Postgres backups and Access files into cleaned TSVs.

Reads the sources read-only through Docker (postgres:16-alpine for pg_restore,
legacy-tools:local for mdbtools; see Dockerfile.legacy-tools) and writes one TSV
per table under ROOT with legacy_tsv conventions, plus ROOT/manifest_db.tsv.

Usage: python extract_db_access.py <BASE> [ROOT]
  BASE: the folder that holds itns-campaign-legacy-dbs/ and backup-latest/
"""
import csv
import io
import os
import re
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from legacy_tsv import append_manifest, write_dataset  # noqa: E402

BASE = sys.argv[1]
ROOT = sys.argv[2] if len(sys.argv) > 2 else os.path.join(BASE, 'itns-campaign-legacy-dbs', 'extracted')
MANIFEST = os.path.join(ROOT, 'manifest_db.tsv')
csv.field_size_limit(1 << 30)

PERSONAL = re.compile(r'(phone|mobile|tlname|tl_name|teamleader|team_leader|leadername|hname|houseowner|'
                      r'householdname|householdheadname|username|userinfo|supervisorname|regionsupervisor|'
                      r'firstname|arabicname|oldname|^name$|^dts$|storekeeper|^supervisor$|whsuper$|^dho$)', re.I)

# (output folder, src_file label, snapshot, {table: (campaign, system, grain, notes)})
SYSDB = ('nmcpsysdb_2024-07-30', 'backup-latest/nmcpsysdb.sql', '2024-07-30 custom pg_dump of nmcpsysdb', {
    'public.c_itns_data_old': ('2018-2022, 11 ITN campaigns', 'legacy_db', 'village report',
                               'report_campaign_id = m_campaign.campaign_code; ids are a subset of nmcpdb_staging.itns_data (50,639 of 50,735)'),
    'public.c_itns_kobo_main_team_staging': ('Dec 2023 Hajjah + Mar 2024', 'kobo', 'team village report',
                                             'raw import; key _uuid; campaign_code 202312/202403; 144 rows are the import errors missing from processed copy c_kobo_itns_team_main (not extracted)'),
    'public.c_itns_kobo_houses_team_staging': ('Mar 2024 phases 2-3', 'kobo', 'household',
                                               'raw import; key house_uuid; parent_report_uid links to the team report; holds all 230,271 house_uuid of Access teamhouses plus 17'),
    'public.e_kobo_itns_team_main_import_errors': ('Dec 2023 + Mar 2024', 'kobo', 'team village report', 'rows rejected by the legacy import'),
    'public.c_kobo_itns_region_main_staging': ('Mar 2024', 'kobo', 'supervisor (region) report', 'same 1,544 report_uuid as Access ITNSMarch2024.dtsmain'),
    'public.c_itns_kobo_region_villages_staging': ('Mar 2024', 'kobo', 'supervisor village line', 'key villageuuid; parent_uuid links to region report'),
    'public.c_itns_kobo_region_assignment_staging': ('Mar 2024', 'kobo', 'supervisor team assignment', ''),
    'public.c_itns_kobo_region_wh_movement_staging': ('Mar 2024', 'kobo', 'warehouse movement', 'same 2,789 imovuid as Access ITNSMarch2024.itnmovement'),
    'public.c_daily_teams_targets': ('Dec 2023 (campaign_id 1), Mar 2024 (16); IRS ids 13-15', 'legacy_db plan', 'team x location x day target', ''),
    'public.c_targets_master': ('legacy campaigns', 'legacy_db plan', 'location target', ''),
    'public.c_daily_targets': ('legacy campaigns', 'legacy_db plan', 'location daily target', ''),
    'public.m_campaign': ('all', 'legacy_db reference', 'campaign', '16 campaigns, ITN and IRS, 2018-2024'),
    'public.m_campaigndays': ('Dec 2023', 'legacy_db reference', 'campaign day', ''),
    'public.m_campaigntypes': ('all', 'legacy_db reference', 'campaign type', ''),
    'public.c_team': ('legacy campaigns', 'legacy_db reference', 'team', ''),
    'public.c_region': ('legacy campaigns', 'legacy_db reference', 'region', ''),
    'public.c_progressmonitoringteam': ('legacy campaigns', 'legacy_db reference', 'progress monitoring team', ''),
    'public.c_warehouses_distribution_points': ('legacy campaigns', 'legacy_db reference', 'warehouse', ''),
    'public.c_wh_inventory_transactions': ('Mar 2024', 'legacy_db', 'warehouse transaction', ''),
    'public.c_whmovementreports': ('Mar 2024', 'kobo', 'warehouse movement report', ''),
    'public.c_wh_ledger': ('legacy campaigns', 'legacy_db', 'warehouse ledger', ''),
    'public.c_wh_transactions': ('legacy campaigns', 'legacy_db', 'warehouse transaction', ''),
    'public.c_wh_inventory_item': ('legacy campaigns', 'legacy_db reference', 'inventory item', ''),
    'public.c_wh_ledger_entity_type': ('legacy campaigns', 'legacy_db reference', 'ledger entity type', ''),
    'public.m_villages_de': ('legacy campaigns', 'legacy_db reference', 'village data element', ''),
    'public.m_villages_de_value_source': ('legacy campaigns', 'legacy_db reference', 'value source', ''),
    'public.m_villages_de_values': ('legacy campaigns', 'legacy_db reference', 'village data element value', ''),
    'nmaster.m_villages_locations': ('all', 'legacy_db reference', 'location', ''),
    'nmaster.m_districts': ('all', 'legacy_db reference', 'district', ''),
    'review.r_daily_teams_targets_progress_review_all': ('Mar 2024', 'legacy_db review', 'target progress', 'planned vs reached per target with full/partial/ongoing/not-targeted flags'),
    'review._r_itns_kobo_main_team_staging_review_all': ('Mar 2024', 'legacy_db review', 'team village report',
                                                          'reports linked to targets (_review_target_id etc.), without the quantity columns; the five per-reviewer copies are identical and not extracted'),
    'review.r_itns_kobo_region_wh_movement_staging_review_all': ('Mar 2024', 'legacy_db review', 'warehouse movement', 'review comments in rswmcomment'),
    'review.r_team_review_all': ('Mar 2024', 'legacy_db review', 'team', ''),
    'review.r_warehouses_distribution_points_review_all': ('Mar 2024', 'legacy_db review', 'warehouse', ''),
    'review.r_progressmonitoringteam_review_all': ('Mar 2024', 'legacy_db review', 'progress monitoring team', ''),
})
STAGING = ('nmcpdb_staging', 'itns-campaign-legacy-dbs/nmcp-db-backup/pg_all_databases.sql.gz#nmcpdb_staging',
           '2026-01-11 pg_dumpall; same row counts as nmcp-postgis-db/nmcpdb_staging.zip of 2023-07-19', {
    'public.itns_data': ('2018-2022, 11 ITN campaigns', 'legacy_db', 'village report', 'superset of nmcpsysdb c_itns_data_old ids (96 more rows); no campaign id column'),
    'public.villages_locations': ('2018-2022', 'legacy_db reference', 'location', 'older location list'),
})
ACCESS = {
    'ITNSHajjaDec2023': ('Dec 2023 Hajjah', {
        'mainhouse': ('kobo', 'team village report', 'key _uuid; 6,375 of its 7,222 distinct _uuid are in nmcpsysdb main staging'),
        'houses': ('kobo', 'household', 'key house_uuid; the only full Dec 2023 household source; parent_report_uid links to mainhouse'),
        'ITNTarget': ('plan', 'team x village target', ''),
        'TargetUnified': ('plan', 'team x village target', ''),
        'ExcludedVillages': ('plan', 'excluded village', ''),
        'teamleaders': ('plan', 'team', ''),
        'supervisor': ('plan', 'supervisor', ''),
        'deviceces': ('operations', 'device to team', ''),
        'warehouse': ('kobo', 'warehouse report', ''),
        'inventory': ('operations', 'warehouse inventory', ''),
        'receivedvsdelivered': ('operations', 'team received vs delivered', ''),
        'wdays': ('lookup', 'work day', ''),
        'hajaa2019': ('legacy', 'village result 2019', ''),
    }),
    'ITNSMarch2024': ('Mar 2024 phases 2-3', {
        'teammain': ('kobo', 'team village report', 'key _uuid; 6,942 of 6,943 _uuid are in nmcpsysdb main staging'),
        'teamhouses': ('kobo', 'household', 'key house_uuid; all in nmcpsysdb houses staging (which has 17 more)'),
        'dtsmain': ('kobo', 'supervisor (region) report', 'same report_uuid set as nmcpsysdb c_kobo_itns_region_main_staging'),
        'dtsvillages': ('kobo', 'supervisor village line', ''),
        'teamassignment': ('kobo', 'supervisor team assignment', ''),
        'itnmovement': ('kobo', 'warehouse movement', 'same imovuid set as nmcpsysdb wh movement staging'),
        'ITNTarget2024': ('plan', 'team x village target', ''),
        'ITNTargetFinal': ('plan', 'team x village target', ''),
        'TargetTeamVillageLevel': ('plan', 'team x village target', ''),
        'TargetVillage': ('plan', 'village target', ''),
        'TargetAggregate': ('plan', 'aggregated target', ''),
        'target': ('plan', 'target', ''),
        'TargetDTSLeevel': ('plan', 'supervisor target', ''),
        'TargetSuperLevel': ('plan', 'supervisor target', ''),
        'DTSIDS': ('plan', 'supervisor id', ''),
        'DTSFTL': ('plan', 'supervisor and team leader list', ''),
        'dtsupervisor': ('plan', 'supervisor to team', ''),
        'teamleaders': ('plan', 'team', ''),
        'teamleadernames': ('plan', 'team', ''),
        'teamwarehouse_allphsess': ('operations', 'team warehouse balance', ''),
        'whsplanned': ('plan', 'warehouse plan', ''),
        'TP': ('plan', 'technical plan per warehouse', ''),
        'whbalancesheet': ('operations', 'warehouse balance', ''),
        'dts_warehouse_summary': ('operations', 'supervisor warehouse summary', ''),
        'workdays': ('lookup', 'work day', ''),
        'entrytype': ('lookup', 'entry type', ''),
        'surveytype': ('lookup', 'survey type', ''),
        'tracker': ('operations', 'reviewer assignment', ''),
        'teamusers': ('operations', 'user', ''),
    }),
    'ITNSDEC2024': ('Dec 2024 phases 1-2', {
        'SubmissionTeamVillage': ('datarun_v1', 'team village submission', 'Activity = phase activity (see phase_activities); old statuses inprogress/full/notargeting'),
        'SubmissionTeamVillage_0ld': ('datarun_v1', 'team village submission', 'earlier table; its SubmissionUid values do not occur in SubmissionTeamVillage'),
        'SubmissionTeamHouseData': ('datarun_v1', 'household row', 'ParentUniqueUid links to the village submission; InputMethod fromlist/addnew'),
        'SubmissionTeamHouseData2': ('datarun_v1', 'household row', ''),
        'SubmissionDTSWarehouse': ('datarun_v1', 'warehouse submission', ''),
        'SubmissionDTSTeamLedger': ('datarun_v1', 'warehouse ledger row', ''),
        'dts_DataSubmission': ('datarun_v1', 'supervisor submission', ''),
        'dts_TeamDistributionDetail': ('datarun_v1', 'supervisor team detail', ''),
        'dts_DataReview': ('datarun_v1', 'supervisor quantity review', ''),
        'teamwh_results': ('datarun_v1', 'team warehouse receipt', ''),
        'teamwh_results_transactions': ('datarun_v1', 'team warehouse receipt barcode row', ''),
        'phase_activities': ('datarun_v1 config', 'phase activity', 'maps phases to DataRun v1 activity uids'),
        'activityteams': ('datarun_v1 config', 'team', ''),
        'users': ('datarun_v1 config', 'user', ''),
        'users_copy': ('datarun_v1 config', 'user', '592 rows differ from users on the 19 shared columns'),
        'itnstargetdec2024': ('plan', 'village target', ''),
        'target_ppd_level': ('plan', 'village target', ''),
        'target_team_level': ('plan', 'team x village target', ''),
        'teamtarget': ('plan', 'team target', ''),
        'dtstarget': ('plan', 'supervisor target', ''),
        'pasttargetfirstphase': ('plan', 'earlier target', ''),
        'pasttargetaggregate': ('plan', 'earlier target', ''),
        'ppcs': ('plan', 'locality code list', ''),
        'warehouse': ('plan', 'warehouse', ''),
        'transportationplan': ('plan', 'warehouse transport plan', ''),
        'outpathwhs': ('plan', 'warehouse', ''),
        'district': ('lookup', 'district', ''),
        'household': ('plan', 'household list loaded to DataRun v1', 'orgunituid, uploadstatus'),
        'targetdec2024houses': ('plan', 'household list', ''),
        'houses_new': ('plan', 'household list', ''),
        'houses_new_old': ('plan', 'household list', 'relation to houses_new not established'),
        'houses_third_phase': ('plan', 'household list', ''),
        'houses_new_hamza': ('kobo', 'household (2021-22 campaigns)', 'Kobo export columns; Hudaydah, Mahwit, Taizz'),
        'houses_2021_reviewed': ('kobo', 'household (2021 campaign, reviewed)', 'Kobo export columns plus review columns'),
        'firstnames': ('lookup', 'first-name normalisation list', ''),
    }),
}

COPY_RE = re.compile(r'^COPY ([^ ]+) \((.*)\) FROM stdin;$')
ESC = {'\\': '\\', 't': '\t', 'n': '\n', 'r': '\r', 'b': '\b', 'f': '\f', 'v': '\v'}


def unescape(field):
    if field == '\\N':
        return None
    if '\\' not in field:
        return field
    return re.sub(r'\\(.)', lambda m: ESC.get(m.group(1), m.group(1)), field)


def personal(header):
    return 'yes' if any(PERSONAL.search(h or '') for h in header) else 'no'


def emit(folder, src_file, snapshot, obj, header, rows, meta, campaign=None):
    out = os.path.join(ROOT, folder, obj + '.tsv')
    n, kept, dropped = write_dataset(rows, header, out, src_file, obj)
    camp, system, grain, notes = (meta if campaign is None else (campaign,) + meta)
    append_manifest(MANIFEST, {
        'dataset_path': os.path.relpath(out, ROOT), 'src_file': src_file, 'src_object': obj, 'src_snapshot': snapshot,
        'campaign': camp, 'system': system, 'grain': grain, 'rows': n, 'columns': kept,
        'dropped_empty_columns': ','.join(dropped), 'personal_data': personal(header), 'notes': notes})
    print(f'{folder}/{obj}: {n} rows, {kept} columns', flush=True)


def copy_blocks(lines):
    """Yield (database, table, header, row generator) per COPY block; consume each generator before the next."""
    db = None
    it = iter(lines)
    for raw in it:
        line = raw.rstrip('\n').rstrip('\r')
        if line.startswith('\\connect '):
            m = re.search(r"dbname='?\"?([^'\"]+)|\\connect \"?([^\" ]+)\"?", line)
            db = (m.group(1) or m.group(2)) if m else None
            continue
        m = COPY_RE.match(line)
        if not m:
            continue
        table = m.group(1).replace('"', '')
        header = [c.strip().strip('"') for c in m.group(2).split(',')]

        def rows():
            for body in it:
                body = body.rstrip('\n').rstrip('\r')
                if body == '\\.':
                    return
                yield [unescape(f) for f in body.split('\t')]
        yield (db, table, header, rows())


def run_pg(folder, src_file, snapshot, tables, cmd, wanted_db=None):
    proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, text=True, encoding='utf-8', errors='replace', bufsize=1 << 20)
    for db, table, header, rows in copy_blocks(proc.stdout):
        if (wanted_db is None or db == wanted_db) and table in tables:
            emit(folder, src_file, snapshot, table, header, rows, tables[table])
        else:
            for _ in rows:
                pass
    proc.wait()


def run_access(name, campaign, tables):
    folder_src = os.path.join(BASE, 'itns-campaign-legacy-dbs')
    src_file = f'itns-campaign-legacy-dbs/{name}.accdb'
    snapshot = f'{name}.accdb'
    for table, meta in tables.items():
        cmd = ['docker', 'run', '--rm', '-v', f'{folder_src}:/data:ro', 'legacy-tools:local', 'mdb-export',
               '-D', '%Y-%m-%d', '-T', '%Y-%m-%d %H:%M:%S', '-b', 'strip', f'/data/{name}.accdb', table]
        proc = subprocess.Popen(cmd, stdout=subprocess.PIPE)
        reader = csv.reader(io.TextIOWrapper(proc.stdout, encoding='utf-8', errors='replace', newline=''))
        header = next(reader)
        emit(name, src_file, snapshot, table, header, reader, meta, campaign=campaign)
        proc.wait()


if __name__ == '__main__':
    os.makedirs(ROOT, exist_ok=True)
    folder, src_file, snapshot, tables = SYSDB
    run_pg(folder, src_file, snapshot, tables,
           ['docker', 'run', '--rm', '-v', f'{os.path.join(BASE, "backup-latest")}:/in:ro', 'postgres:16-alpine',
            'pg_restore', '-a', '-f', '-', '/in/nmcpsysdb.sql'])
    folder, src_file, snapshot, tables = STAGING
    run_pg(folder, src_file, snapshot, tables,
           ['zcat', os.path.join(BASE, 'itns-campaign-legacy-dbs', 'nmcp-db-backup', 'pg_all_databases.sql.gz')],
           wanted_db='nmcpdb_staging')
    for name, (campaign, tables) in ACCESS.items():
        run_access(name, campaign, tables)
    print('done')
