#!/usr/bin/env bash
# Installs the ITN refresh timer on postgresql.lab from a repository checkout. Run only on the owner's go:
#   sudo activities/itn/operations/install_itn_refresh_timer.sh
set -euo pipefail

if [[ "$(id -u)" -ne 0 ]]; then
    printf 'run this installer as root\n' >&2
    exit 1
fi

operations_directory="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

install -d -m 0755 /usr/local/libexec/datarun-analytics
install -m 0755 "${operations_directory}/refresh_itn.sh" /usr/local/libexec/datarun-analytics/refresh_itn.sh
install -m 0644 \
    "${operations_directory}/systemd/datarun-itn-refresh.service" \
    "${operations_directory}/systemd/datarun-itn-refresh.timer" \
    /etc/systemd/system/

systemctl daemon-reload
systemctl enable --now datarun-itn-refresh.timer

printf 'installed_timer=datarun-itn-refresh.timer\n'
printf 'manual_check=systemctl start datarun-itn-refresh.service\n'
