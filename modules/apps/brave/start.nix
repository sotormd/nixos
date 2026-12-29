{
  lib,
  coreutils,
  nssTools,
  writeShellScriptBin,
  executable,
  vars,
}:

let
  certutil = lib.getExe' nssTools "certutil";
  c = lib.getExe' coreutils;
in
writeShellScriptBin "brave-start" ''
  set -euo pipefail

  # configure certificates
  # see https://github.com/chromium/chromium/blob/main/docs/linux/cert_management.md
  db="$HOME/.local/share/pki/nssdb"
  ${c "mkdir"} -p "$db"
  ${certutil} -N -d "sql:$db" --empty-password
  ${lib.concatMapStringsSep "\n" (certificate: ''
      pem=$(${lib.getExe' coreutils "mktemp"})
      ${c "cat"} > "$pem" <<'CERTIFICATE'
    ${certificate}
    CERTIFICATE
      ${certutil} -A -d "sql:$db" -t "C,," -n "nixos:$(${c "sha256sum"} "$pem" | ${c "cut"} -c1-16)" -i "$pem"
      ${c "rm"} "$pem"
  '') vars.network.certificates}

  # start brave
  exec ${lib.getExe executable} "$@"
''
