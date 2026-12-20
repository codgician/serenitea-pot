# Reference: https://nixos.org/manual/nixos/stable/#module-services-postgres-upgrading

{ config, pkgs, ... }:
let
  cfg = config.codgician.services.postgresql;
  newPostgres = pkgs.postgresql.withPackages config.services.postgresql.extensions;
  oldPostgres = config.services.postgresql.finalPackage;
  user = "postgres";
  group = "postgres";
in
pkgs.writeShellApplication {
  name = "upgrade-pg-cluster";
  runtimeInputs = with pkgs; [
    coreutils
    gnugrep
    systemd
  ];
  text = ''
    set -eux
    # XXX it's perhaps advisable to stop all services that depend on postgresql
    systemctl stop postgresql.service

    export NEWDATA="${cfg.dataDir}/${newPostgres.psqlSchema}"
    export NEWBIN="${newPostgres}/bin"
    export OLDDATA="${config.services.postgresql.dataDir}"
    export OLDBIN="${oldPostgres}/bin"

    # install -d -m 0700 -o ${user} -g ${group} "$NEWDATA"
    mkdir -p "$NEWDATA"
    chmod -R 700 "$NEWDATA"
    chown -R ${user}:${group} "$NEWDATA"

    # pg_upgrade needs matching data checksum settings; initdb enables them by default since 18.
    checksums=--no-data-checksums
    if "$OLDBIN/pg_controldata" -D "$OLDDATA" | grep '^Data page checksum version: *[1-9]' > /dev/null; then
      checksums=--data-checksums
    fi

    cd "$NEWDATA"
    sudo -u ${user} "$NEWBIN/initdb" -D "$NEWDATA" "$checksums"

    sudo -u ${user} "$NEWBIN/pg_upgrade" \
      --old-datadir "$OLDDATA" --new-datadir "$NEWDATA" \
      --old-bindir "$OLDBIN" --new-bindir "$NEWBIN" \
      "$@"

    echo "If everything goes well, the newly migrated data is located in ''${NEWDATA}."
    echo "Switch to a configuration using PostgreSQL ${newPostgres.psqlSchema}; it reads ''${NEWDATA}."
  '';
}
