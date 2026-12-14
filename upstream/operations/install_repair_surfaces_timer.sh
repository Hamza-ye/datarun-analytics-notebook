#!/usr/bin/env bash
# Installs the surface repair and its timer on postgresql.lab from a repository checkout. Run only on the owner's go,
# and again whenever a surfaces list or a file it names changes, so a repair never brings back an old definition:
#   sudo upstream/operations/install_repair_surfaces_timer.sh
set -euo pipefail

if [[ "$(id -u)" -ne 0 ]]; then
    printf 'run this installer as root\n' >&2
    exit 1
fi

repository_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
target_root=/usr/local/share/datarun-analytics
install -d -m 0755 /usr/local/libexec/datarun-analytics
install -m 0755 "$repository_root/upstream/operations/repair_surfaces.sh" /usr/local/libexec/datarun-analytics/

for list in "$repository_root"/upstream/operations/surfaces.tsv "$repository_root"/activities/*/operations/surfaces.tsv; do
    folder="$(dirname "$(dirname "${list#"$repository_root/"}")")"     # upstream, or activities/<name>
    scripts="$folder/scripts"
    [[ "$folder" == upstream ]] && scripts=upstream
    install -d -m 0755 "$target_root/$folder/operations" "$target_root/$scripts"
    install -m 0644 "$list" "$target_root/$folder/operations/"
    grep -v '^#' "$list" | cut -f2 | sort -u | while read -r file; do
        install -m 0644 "$repository_root/$scripts/$file" "$target_root/$scripts/"
    done
done
install -m 0644 "$repository_root"/upstream/operations/systemd/datarun-repair-surfaces.{service,timer} /etc/systemd/system/

systemctl daemon-reload
systemctl enable --now datarun-repair-surfaces.timer
printf 'installed_timer=datarun-repair-surfaces.timer\n'
