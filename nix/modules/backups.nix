{
  config,
  lib,
  pkgs,
  ...
}: {
  sops.secrets.restic_password = {
    sopsFile = ../secrets/restic.yaml;
  };
  sops.secrets.restic_env = {
    sopsFile = ../secrets/restic.yaml;
  };
  services.restic.backups.r2 = {
    repository = "s3:https://15c692d706df5bc4652452d26fd78d47.r2.cloudflarestorage.com/homelab-backups/${config.networking.hostName}";
    passwordFile = config.sops.secrets.restic_password.path;
    environmentFile = config.sops.secrets.restic_env.path;
    initialize = true;
    paths =
      [
        "/var/lib/rancher/k3s/storage"
        "/var/lib/restic-staging"
      ]
      ++ lib.optionals (config.services.k3s.role == "server") [
        "/var/lib/rancher/k3s/server/db/snapshots"
        "/var/lib/rancher/k3s/server/token"
      ];
    exclude = [
      "/var/lib/rancher/k3s/storage/**/*.db"
      "/var/lib/rancher/k3s/storage/**/*.sqlite"
      "/var/lib/rancher/k3s/storage/**/*.sqlite3"
      "/var/lib/rancher/k3s/storage/**/*-wal"
      "/var/lib/rancher/k3s/storage/**/*-shm"
      "/var/lib/rancher/k3s/storage/**/*-journal"
      "/var/lib/rancher/k3s/storage/*_monitoring_server-volume-victoriametrics-*"
      "/var/lib/rancher/k3s/storage/*_monitoring_server-volume-victoria-logs-*"
      "/var/lib/rancher/k3s/storage/*_media_jellyfin-config/cache"
      "/var/lib/rancher/k3s/storage/*_media_jellyfin-config/data/metadata"
      "/var/lib/rancher/k3s/storage/*_games_minecraft-data"
      "/var/lib/rancher/k3s/storage/*_household_copyparty-cfg/hists"
    ];
    backupPrepareCommand =
      ''
        set -euo pipefail
        src=/var/lib/rancher/k3s/storage
        dst=/var/lib/restic-staging
        orig_mode="$(stat -c %a "$src")"
        trap 'chmod "$orig_mode" "$src"' EXIT
        chmod 0711 "$src"
        rm -rf "''${dst:?}"
        install -d -m 0711 "$dst"
        find "$src" \( \
          -path "$src/*_monitoring_server-volume-victoriametrics-*" -o \
          -path "$src/*_monitoring_server-volume-victoria-logs-*" -o \
          -path "$src/*_media_jellyfin-config/cache" -o \
          -path "$src/*_media_jellyfin-config/data/metadata" -o \
          -path "$src/*_games_minecraft-data" -o \
          -path "$src/*_household_copyparty-cfg/hists" \
        \) -prune -o -type f \( -name '*.db' -o -name '*.sqlite' -o -name '*.sqlite3' \) -print0 |
          while IFS= read -r -d "" db; do
            magic="$(LC_ALL=C head -c 15 "$db" | tr -d '\000')"
            if [ "$magic" != "SQLite format 3" ]; then
              echo "restic-prepare: skipping non-SQLite file $db"
              continue
            fi
            rel="''${db#"$src"/}"
            leaf="$dst/$(dirname "$rel")"
            install -d -m 0755 "$leaf"
            uid="$(stat -c %u "$db")"
            gid="$(stat -c %g "$db")"
            chown "$uid:$gid" "$leaf"
            chmod 0700 "$leaf"
            ${pkgs.util-linux}/bin/setpriv --reuid="$uid" --regid="$gid" --clear-groups \
              ${pkgs.sqlite}/bin/sqlite3 -cmd ".timeout 30000" "$db" ".backup '$dst/$rel'"
          done
      ''
      + lib.optionalString (config.services.k3s.role == "server") ''
        # Decoupled from `set -e` so a transient SeaweedFS blip does not abort etcd/k3s-token backups.
        if ${config.services.k3s.package}/bin/k3s kubectl -n seaweedfs exec seaweedfs-master-0 -- sh -c 'rm -f /tmp/filer.meta && echo "fs.meta.save -o /tmp/filer.meta /" | weed shell -master=127.0.0.1:9333 -filer=seaweedfs-filer-client:8888 1>&2 && cat /tmp/filer.meta && rm -f /tmp/filer.meta' > /var/lib/restic-staging/seaweedfs-filer.meta.tmp \
          && test -s /var/lib/restic-staging/seaweedfs-filer.meta.tmp; then
          mv /var/lib/restic-staging/seaweedfs-filer.meta.tmp /var/lib/restic-staging/seaweedfs-filer.meta
          meta_size="$(${pkgs.coreutils}/bin/stat -c %s /var/lib/restic-staging/seaweedfs-filer.meta)"
          printf 'seaweedfs_filer_meta_last_success_timestamp_seconds %s\nseaweedfs_filer_meta_size_bytes %s\n' "$(${pkgs.coreutils}/bin/date +%s)" "$meta_size" > /var/lib/node-exporter/textfile/seaweedfs-meta.prom.tmp
          mv /var/lib/node-exporter/textfile/seaweedfs-meta.prom.tmp /var/lib/node-exporter/textfile/seaweedfs-meta.prom
        else
          echo "restic-prepare: WARNING: seaweedfs filer metadata export failed; continuing with etcd/token backup" >&2
          rm -f /var/lib/restic-staging/seaweedfs-filer.meta.tmp
        fi
      '';
    backupCleanupCommand = "rm -rf /var/lib/restic-staging/*";
    timerConfig = {
      OnCalendar = "03:30";
      RandomizedDelaySec = "30m";
      Persistent = true;
    };
    pruneOpts = ["--keep-daily 7" "--keep-weekly 4" "--keep-monthly 6"];
    runCheck = true;
    checkOpts = ["--read-data-subset=5%"];
    inhibitsSleep = true;
  };
  systemd.tmpfiles.rules = [
    "d /var/lib/node-exporter/textfile 0755 root root -"
    "d /var/lib/rancher/k3s/storage 0700 root root -"
  ];
  systemd.services.restic-backups-r2.serviceConfig.ExecStartPost = [
    (pkgs.writeShellScript "restic-prom" (''
        set -eu
        d=/var/lib/node-exporter/textfile
        printf 'restic_last_success_timestamp_seconds{repo="r2"} %s\n' "$(${pkgs.coreutils}/bin/date +%s)" > "$d/restic.prom.tmp"
        mv "$d/restic.prom.tmp" "$d/restic.prom"
      ''
      + lib.optionalString (config.services.k3s.role == "server") ''
        snap_dir=/var/lib/rancher/k3s/server/db/snapshots
        if [ -d "$snap_dir" ]; then
          newest="$(${pkgs.findutils}/bin/find "$snap_dir" -maxdepth 1 -type f -printf '%T@\n' | ${pkgs.coreutils}/bin/sort -n | ${pkgs.coreutils}/bin/tail -n1 | ${pkgs.coreutils}/bin/cut -d. -f1)"
          if [ -n "$newest" ]; then
            snap_count="$(${pkgs.findutils}/bin/find "$snap_dir" -maxdepth 1 -type f | ${pkgs.coreutils}/bin/wc -l)"
            printf 'etcd_last_snapshot_timestamp_seconds %s\netcd_snapshot_count %s\n' "$newest" "$snap_count" > "$d/etcd.prom.tmp"
            mv "$d/etcd.prom.tmp" "$d/etcd.prom"
          fi
        fi
      ''))
  ];
}
