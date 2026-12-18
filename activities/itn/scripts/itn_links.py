"""Report links for the ITN 2026 campaign (roadmap W6), served by `itn.py links`: a report is built when its link is
opened, so a reader needs only the link: no login, no Excel driver, no tunnel.

No link holds household names (roadmap, Personal data); those stay in the operation room's live workbooks. Each file
is a snapshot of the latest good refresh and is kept until the next one, so the database is read once per refresh
and link, not once per reader:

    /itn/deck.pdf, /itn/deck.pptx [?phase=1|2|3]   the daily briefing; default the latest phase with visits
    /itn/overview.xlsx                              districts, supervisors and warehouse piles
    /itn/district.xlsx?district=CODE                one district's villages, reports, teams, piles and team days
    /itn/warehouse.xlsx?warehouse=CODE              the same for the teams a warehouse supplies
    /itn/supervisor.xlsx?supervisor=CODE            the same for one supervisor's teams
    /itn/team.xlsx?team=CODE                        the same for one team, without piles (a pile is a supervisor's)
    /itn/health                                     the refresh the files come from

Codes are DataRun's: the district's and the warehouse's org unit codes, and the team codes (a supervisor's starts
with S). An unknown code gets 404 without a build. On postgresql.lab the service runs as datarun-itn-links, as the
OS user itn_reader, which logs in as the read-only role of that name through the local socket
(../operations/README.md).
"""
import re
import sys
import threading
import traceback
from collections import OrderedDict
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from tempfile import TemporaryDirectory
from urllib.parse import parse_qs, urlsplit

import itn
import itn_briefing
import itn_workbook

PREFIX = '/itn/'
SCOPED = ('district', 'warehouse', 'supervisor', 'team')  # each is its file's name and its parameter (SCOPES)
TYPES = {'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', 'pdf': 'application/pdf',
         'pptx': 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
         'txt': 'text/plain; charset=utf-8'}
CACHE_BYTES = 100_000_000  # built files kept in memory, the least recently opened dropped first
BUILDS = threading.BoundedSemaphore(2)  # builds at once, so a burst of readers never loads the database server
DECK = threading.Lock()  # one LibreOffice conversion at a time
INDEX = ('ITN 2026 report links. Each file is built from the latest refresh; open the link again for newer data.\n'
         'Household names are not in these files.\n\n' + '\n'.join(
             line.strip() for line in __doc__.split('\n\n')[2].splitlines()) + '\n')


class Links:
    def __init__(self, src, tgt, label):
        self.src, self.tgt, self.label = src, tgt, label
        self.lock = threading.Lock()  # guards everything below
        self.cache, self.size = OrderedDict(), 0  # (file, code, phase) -> (refresh run, {extension: bytes})
        self.building = {}  # (file, code, phase) -> lock, so one build serves readers who ask at the same time
        self.codes = (None, {})  # (refresh run, {parameter: {code: value the sheets filter on}})

    def query(self, sql):
        return [line.split('\t') for line in itn.psql(sql, self.src, self.tgt, tuples=True, readonly=True).splitlines()
                if line]

    def latest(self):
        """The latest good refresh run and when it finished (Yemen time), as the workbooks' "as of" reads it."""
        rows = self.query(f"""SELECT run_id, to_char(finished_at AT TIME ZONE 'Asia/Aden', 'YYYY-MM-DD HH24:MI')
            FROM "{self.tgt}".itn_refresh_log WHERE outcome IN ('succeeded', 'no_change')
            ORDER BY run_id DESC LIMIT 1;""")
        return rows[0] if rows else ['0', '–']

    def known(self, run):
        """The codes a link may carry, read once per refresh run."""
        with self.lock:
            if self.codes[0] == run:
                return self.codes[1]
        codes = {name: {} for name in SCOPED}
        for district_code, district, warehouse, supervisor, team in self.query(
                f"""SELECT DISTINCT district_code, district, warehouse, supervisor_team, team_code
                FROM "{self.tgt}".itn_assignment_context;"""):
            codes['district'][district_code] = district  # links carry the code; the sheets filter on the name
            for name, code in (('warehouse', warehouse), ('supervisor', supervisor), ('team', team)):
                codes[name][code] = code
        for found in codes.values():
            found.pop('', None)
        with self.lock:
            self.codes = (run, codes)
        return codes

    def files(self, key, run, make):
        """The files for key from this refresh run: from the cache, else built once by make()."""
        with self.lock:
            hit = self.cache.get(key)
            if hit and hit[0] == run:
                self.cache.move_to_end(key)
                return hit[1]
            building = self.building.setdefault(key, threading.Lock())
        with building:
            with self.lock:
                hit = self.cache.get(key)
                if hit and hit[0] == run:
                    return hit[1]
            with BUILDS:
                made = make()
            with self.lock:
                old = self.cache.pop(key, None)
                self.size += sum(map(len, made.values())) - (sum(map(len, old[1].values())) if old else 0)
                self.cache[key] = (run, made)
                while self.size > CACHE_BYTES and len(self.cache) > 1:
                    _, (_, dropped) = self.cache.popitem(last=False)
                    self.size -= sum(map(len, dropped.values()))
            return made

    def deck(self, phase):
        with DECK, TemporaryDirectory() as tmp:
            path = itn_briefing.briefing(self.src, self.tgt, phase, tmp, self.label)
            made = {'pptx': path.read_bytes()}
            if path.with_suffix('.pdf').exists():
                made['pdf'] = path.with_suffix('.pdf').read_bytes()
            return made

    def answer(self, path, params):
        """(status, extension, body, file name) for a request."""
        if path in (PREFIX, PREFIX.rstrip('/')):
            return 200, 'txt', INDEX.encode(), None
        name, _, extension = path[len(PREFIX):].partition('.') if path.startswith(PREFIX) else ('', '', '')
        run, as_of = self.latest()
        if name == 'health' and not extension:
            return 200, 'txt', f'refresh run {run}, finished {as_of} (Yemen time), from {self.tgt}\n'.encode(), None
        value = (params.get(name) or [''])[0]
        phase = (params.get('phase') or [''])[0]
        if name == 'deck' and extension in ('pdf', 'pptx') and phase in ('', '1', '2', '3'):
            key, make = ('deck', '', phase), lambda: self.deck(int(phase) if phase else None)
        elif name == 'overview' and extension == 'xlsx':
            key, make = ('overview', '', ''), lambda: {'xlsx': itn_workbook.build(self.tgt, public=True)[0]}
        elif name in SCOPED and extension == 'xlsx':
            scoped = self.known(run)[name].get(value)
            if scoped is None:
                return 404, 'txt', f'No {name} with code "{value[:40]}" in the ITN 2026 route.\n'.encode(), None
            key, make = (name, value, ''), lambda: {'xlsx': itn_workbook.build(self.tgt, (name, scoped), public=True)[0]}
        else:
            return 404, 'txt', b'No such report. The links are listed at ' + PREFIX.encode() + b'\n', None
        made = self.files(key, run, make)
        if extension not in made:
            return 404, 'txt', b'No PDF here: LibreOffice is not installed. deck.pptx has the same slides.\n', None
        stem = '_'.join(part for part in ('itn', name, value, f'phase{phase}' if phase else '', as_of) if part)
        return 200, extension, made[extension], re.sub(r'[^\w.-]+', '_', stem, flags=re.ASCII) + '.' + extension


class Handler(BaseHTTPRequestHandler):
    links = None  # set by serve()
    server_version = 'itn-links'

    def do_GET(self):
        url = urlsplit(self.path)
        try:
            status, extension, body, filename = self.links.answer(url.path, parse_qs(url.query))
        except (Exception, SystemExit):  # psql reports its errors by exiting
            traceback.print_exc()
            status, extension, filename = 500, 'txt', None
            body = b'The report could not be built. Try again in a few minutes.\n'
        self.send_response(status)
        self.send_header('Content-Type', TYPES[extension])
        self.send_header('Content-Length', str(len(body)))
        self.send_header('Cache-Control', 'no-cache')  # a link always gives the latest refresh
        if filename:
            self.send_header('Content-Disposition', f'{"inline" if extension == "pdf" else "attachment"}; '
                                                    f'filename="{filename}"')
        self.end_headers()
        self.wfile.write(body)


def serve(src, tgt, label, bind, port):
    Handler.links = Links(src, tgt, label)
    server = ThreadingHTTPServer((bind, port), Handler)
    print(f'ITN report links from {tgt} on http://{bind}:{port}{PREFIX}', flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        sys.exit(0)
