#!/usr/bin/env bash
# Installs or updates the ITN report link service on postgresql.lab (README.md beside this file lists what it adds and
# how to remove it). Run as root from a deploy copy of the repository; rerun whenever itn.py, itn_workbook.py,
# itn_briefing.py or itn_links.py changes.
set -euo pipefail

if [[ "$(id -u)" -ne 0 ]]; then
    printf 'run this installer as root\n' >&2
    exit 1
fi

operations_directory="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
scripts_directory="$(cd "${operations_directory}/../scripts" && pwd)"
share_directory=/usr/local/share/datarun-analytics/activities/itn/scripts
venv=/opt/datarun-itn-links/venv

# LibreOffice turns the deck into PDF. Noto has the Arabic letters, and Carlito has Calibri's widths, so the slides
# keep the layout PowerPoint gives them.
export DEBIAN_FRONTEND=noninteractive
export NEEDRESTART_SUSPEND=1  # an install here must never restart PostgreSQL or any other service
apt-get update -qq
apt-get install -y -qq --no-install-recommends \
    python3-venv libreoffice-impress-nogui fonts-noto-core fonts-crosextra-carlito

# The local peer rule logs this OS user in as the read-only role of the same name: no password is stored.
id itn_reader >/dev/null 2>&1 || useradd --system --user-group --no-create-home \
    --home-dir /var/lib/datarun-itn-links --shell /usr/sbin/nologin itn_reader

[[ -x "${venv}/bin/python" ]] || python3 -m venv "${venv}"
"${venv}/bin/pip" install -q --disable-pip-version-check -r "${operations_directory}/links_requirements.txt"

install -d -m 0755 "${share_directory}"
install -m 0644 \
    "${scripts_directory}/itn.py" \
    "${scripts_directory}/itn_workbook.py" \
    "${scripts_directory}/itn_briefing.py" \
    "${scripts_directory}/itn_links.py" \
    "${share_directory}/"
install -m 0644 "${operations_directory}/systemd/datarun-itn-links.service" /etc/systemd/system/

systemctl daemon-reload
systemctl enable datarun-itn-links.service
systemctl restart datarun-itn-links.service
sleep 3
curl -fsS http://127.0.0.1:8090/itn/health
