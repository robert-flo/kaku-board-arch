#!/usr/bin/env bash

# Contrato de empaquetado de kaku-board-arch:
# 1. Valida metadatos de PKGBUILD y consistencia contra .SRCINFO (offline, en CI).
# 2. Verifica que PKGBUILD no fija rutas ni variables de estación de trabajo.
# 3. Comprueba compatibilidad real con scripts/update_package.sh en copia temporal.
# 4. Ejecuta package() en un árbol fixture para validar DESTDIR, PREFIX=/usr y licencias.
# 5. Cuando existe un artefacto .pkg.tar.zst (PKG_FILE o ./kaku-board-*.pkg.tar.zst),
#    verifica su contenido real: binario, .desktop, íconos 256x256 y 48x48 y licencias.

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT_DIR
PACKAGE_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
readonly PACKAGE_DIR

readonly PKGBUILD="$PACKAGE_DIR/PKGBUILD"
readonly SRCINFO="$PACKAGE_DIR/.SRCINFO"

die() {
  printf 'FAIL: %s\n' "$1" >&2
  exit 1
}

assert_srcinfo_entry() {
  local key="$1"
  local expected="$2"
  grep -qxF $'\t'"${key} = ${expected}" "$SRCINFO" \
    || die ".SRCINFO no declara '${key} = ${expected}'"
}

test_metadata_and_srcinfo_contract() {
  local pinned declared pkgver

  [[ -f "$PKGBUILD" ]] || die "falta PKGBUILD"
  [[ -f "$SRCINFO" ]] || die "falta .SRCINFO"

  grep -qxF "pkgname=kaku-board" "$PKGBUILD" \
    || die "PKGBUILD debe declarar pkgname=kaku-board"
  grep -qxF "arch=('x86_64')" "$PKGBUILD" \
    || die "PKGBUILD debe declarar arch=('x86_64')"
  grep -qxF "url='https://github.com/kaku-app/kaku-board'" "$PKGBUILD" \
    || die "PKGBUILD no apunta a kaku-app/kaku-board"
  grep -qxF 'source=("${pkgname}-${pkgver}.tar.gz::${url}/archive/refs/tags/v${pkgver}.tar.gz")' "$PKGBUILD" \
    || die "PKGBUILD no ancla la fuente al tarball del tag estable v\${pkgver}"
  grep -qF "cargo build --release --locked" "$PKGBUILD" \
    || die "build() debe compilar con cargo build --release --locked"
  grep -qF 'DESTDIR="${pkgdir}" PREFIX=/usr' "$PKGBUILD" \
    || die "package() debe invocar el instalador con DESTDIR=\"\${pkgdir}\" PREFIX=/usr"

  pkgver="$(awk -F= '/^pkgver=/{print $2; exit}' "$PKGBUILD")"
  [[ $pkgver =~ ^[0-9]+([.][0-9]+)*$ ]] \
    || die "pkgver inválido en PKGBUILD: ${pkgver:-<vacío>}"

  if grep -qF 'SKIP' "$PKGBUILD"; then
    die "PKGBUILD no puede usar sha256sums=('SKIP')"
  fi

  pinned="$(awk -F "'" '
    /^sha256sums=\(/ { in_sums = 1; next }
    in_sums && /^\)/ { exit }
    in_sums && /^[[:space:]]*'\''[0-9a-f]{64}'\''[[:space:]]*$/ { print $2; exit }
  ' "$PKGBUILD")"
  [[ $pinned =~ ^[0-9a-f]{64}$ ]] \
    || die "PKGBUILD debe fijar sha256sums en formato multilínea de 64 hex"

  declared="$(awk '/^\tsha256sums = /{print $3; exit}' "$SRCINFO")"
  [[ $declared == "$pinned" ]] \
    || die "sha256sums en .SRCINFO ($declared) difiere del PKGBUILD ($pinned)"

  assert_srcinfo_entry "pkgver" "$pkgver"
  assert_srcinfo_entry "arch" "x86_64"
  assert_srcinfo_entry "depends" "gtk4"
  assert_srcinfo_entry "makedepends" "rust"
  assert_srcinfo_entry "makedepends" "cargo"
  assert_srcinfo_entry "makedepends" "gtk4"
  assert_srcinfo_entry "makedepends" "pkgconf"
  assert_srcinfo_entry "license" "MIT"
  assert_srcinfo_entry "license" "OFL-1.1"
  assert_srcinfo_entry "options" "!debug"
  assert_srcinfo_entry "options" "!lto"
}

test_no_workstation_hardcoding() {
  if grep -En '/home/|OPENBOARD_DB|KAKU_BOARD_DB|/var/lib/kaku|/srv/' "$PKGBUILD" "$SRCINFO"; then
    die "PKGBUILD/.SRCINFO no deben fijar rutas de estación de trabajo ni de base de datos"
  fi
}

test_update_package_compatibility() {
  local tmp_dir updated_ver updated_sha new_sha
  local update_script="$PACKAGE_DIR/scripts/update_package.sh"
  [[ -f "$update_script" ]] || die "falta scripts/update_package.sh"

  tmp_dir="$(mktemp -d "${TMPDIR:-/tmp}/kaku-board-arch-update.XXXXXX")"
  # shellcheck disable=SC2064
  trap "rm -rf '$tmp_dir'" RETURN

  cp "$PKGBUILD" "$tmp_dir/PKGBUILD"
  new_sha="aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"

  PKGBUILD_PATH="$tmp_dir/PKGBUILD" \
  UPSTREAM_VERSION="9.9.9" \
  ARCHIVE_SHA256="$new_sha" \
    bash "$update_script" >/dev/null

  updated_ver="$(awk -F= '/^pkgver=/{print $2; exit}' "$tmp_dir/PKGBUILD")"
  updated_sha="$(grep -oE '[0-9a-f]{64}' "$tmp_dir/PKGBUILD" | head -n 1)"
  [[ $updated_ver == "9.9.9" ]] || die "update_package.sh no actualizó pkgver (obtenido: $updated_ver)"
  [[ $updated_sha == "$new_sha" ]] || die "update_package.sh no actualizó sha256sums"
}

test_package_function_staging() {
  local tmp_dir src_root pkg_root desktop_file
  tmp_dir="$(mktemp -d "${TMPDIR:-/tmp}/kaku-board-arch-stage.XXXXXX")"
  # shellcheck disable=SC2064
  trap "rm -rf '$tmp_dir'" RETURN

  local pkgver
  pkgver="$(awk -F= '/^pkgver=/{print $2; exit}' "$PKGBUILD")"
  src_root="$tmp_dir/src/kaku-board-${pkgver}"
  pkg_root="$tmp_dir/pkg"
  mkdir -p "$src_root/linux/fonts" "$pkg_root"

  printf 'MIT License\n' > "$src_root/LICENSE"
  printf 'SIL OPEN FONT LICENSE Version 1.1\n' > "$src_root/linux/fonts/Inter-LICENSE.txt"

  cat > "$src_root/linux/install.sh" <<'EOF'
#!/bin/sh
set -eu
[ -n "${DESTDIR:-}" ] || { echo "DESTDIR missing" >&2; exit 1; }
[ "${PREFIX:-}" = "/usr" ] || { echo "PREFIX must be /usr, got ${PREFIX:-<empty>}" >&2; exit 1; }
[ "${CARGO_TARGET_DIR:-}" = "target" ] || { echo "CARGO_TARGET_DIR must be target" >&2; exit 1; }

destdir="${DESTDIR%/}"
prefix="${PREFIX%/}"
bin="${destdir}${prefix}/bin"
data="${destdir}${prefix}/share"
id="io.github.kaku.Board"

mkdir -p "$bin" "$data/applications" \
  "$data/icons/hicolor/256x256/apps" \
  "$data/icons/hicolor/48x48/apps"
printf '#!/bin/sh\nexit 0\n' > "$bin/kaku-board"
chmod 755 "$bin/kaku-board"
printf 'png256' > "$data/icons/hicolor/256x256/apps/$id.png"
printf 'png48' > "$data/icons/hicolor/48x48/apps/$id.png"
cat > "$data/applications/$id.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=KakuBoard
Exec=${prefix}/bin/kaku-board
Icon=${id}
StartupWMClass=${id}
DESKTOP
EOF
  chmod +x "$src_root/linux/install.sh"

  (
    # shellcheck disable=SC1090
    source "$PKGBUILD"
    export srcdir="$tmp_dir/src"
    export pkgdir="$pkg_root"
    package
  )

  [[ -x "$pkg_root/usr/bin/kaku-board" ]] \
    || die "package() no instaló /usr/bin/kaku-board ejecutable"
  desktop_file="$pkg_root/usr/share/applications/io.github.kaku.Board.desktop"
  [[ -f "$desktop_file" ]] || die "package() no instaló io.github.kaku.Board.desktop"
  grep -qxF "Exec=/usr/bin/kaku-board" "$desktop_file" \
    || die ".desktop no apunta a Exec=/usr/bin/kaku-board"
  grep -qxF "Icon=io.github.kaku.Board" "$desktop_file" \
    || die ".desktop no declara Icon=io.github.kaku.Board"
  grep -qxF "StartupWMClass=io.github.kaku.Board" "$desktop_file" \
    || die ".desktop no declara StartupWMClass=io.github.kaku.Board"
  [[ -f "$pkg_root/usr/share/icons/hicolor/256x256/apps/io.github.kaku.Board.png" ]] \
    || die "falta ícono 256x256"
  [[ -f "$pkg_root/usr/share/icons/hicolor/48x48/apps/io.github.kaku.Board.png" ]] \
    || die "falta ícono 48x48"
  [[ -f "$pkg_root/usr/share/licenses/kaku-board/LICENSE" ]] \
    || die "falta licencia MIT en /usr/share/licenses/kaku-board/LICENSE"
  [[ -f "$pkg_root/usr/share/licenses/kaku-board/Inter-LICENSE.txt" ]] \
    || die "falta licencia Inter OFL en /usr/share/licenses/kaku-board/Inter-LICENSE.txt"
}

verify_built_pkg_artifact() {
  local pkg_file="$1"
  local tmp_dir desktop_file icon256 icon48

  [[ -f "$pkg_file" ]] || die "artefacto no encontrado: $pkg_file"
  command -v bsdtar >/dev/null 2>&1 || die "bsdtar es requerido para inspeccionar $pkg_file"

  tmp_dir="$(mktemp -d "${TMPDIR:-/tmp}/kaku-board-arch-pkg.XXXXXX")"
  # shellcheck disable=SC2064
  trap "rm -rf '$tmp_dir'" RETURN

  bsdtar -xf "$pkg_file" -C "$tmp_dir"

  [[ -x "$tmp_dir/usr/bin/kaku-board" && -s "$tmp_dir/usr/bin/kaku-board" ]] \
    || die "artefacto sin /usr/bin/kaku-board ejecutable y no vacío"

  desktop_file="$tmp_dir/usr/share/applications/io.github.kaku.Board.desktop"
  [[ -f "$desktop_file" ]] || die "artefacto sin $desktop_file"
  grep -qxF "Exec=/usr/bin/kaku-board" "$desktop_file" \
    || die "artefacto: .desktop sin Exec=/usr/bin/kaku-board"
  grep -qxF "Icon=io.github.kaku.Board" "$desktop_file" \
    || die "artefacto: .desktop sin Icon=io.github.kaku.Board"
  grep -qxF "StartupWMClass=io.github.kaku.Board" "$desktop_file" \
    || die "artefacto: .desktop sin StartupWMClass=io.github.kaku.Board"
  if grep -qF '/home/' "$desktop_file"; then
    die "artefacto: .desktop contiene ruta de /home/"
  fi

  icon256="$tmp_dir/usr/share/icons/hicolor/256x256/apps/io.github.kaku.Board.png"
  icon48="$tmp_dir/usr/share/icons/hicolor/48x48/apps/io.github.kaku.Board.png"
  [[ -s "$icon256" ]] || die "artefacto sin ícono 256x256"
  [[ -s "$icon48" ]] || die "artefacto sin ícono 48x48"

  if command -v file >/dev/null 2>&1; then
    file "$icon256" | grep -q 'PNG image data, 256 x 256' \
      || die "ícono 256x256 no es un PNG de 256x256: $(file "$icon256")"
    file "$icon48" | grep -q 'PNG image data, 48 x 48' \
      || die "ícono 48x48 no es un PNG de 48x48: $(file "$icon48")"
  fi

  grep -q 'MIT License' "$tmp_dir/usr/share/licenses/kaku-board/LICENSE" \
    || die "artefacto sin licencia MIT válida"
  grep -q 'SIL OPEN FONT LICENSE' "$tmp_dir/usr/share/licenses/kaku-board/Inter-LICENSE.txt" \
    || die "artefacto sin licencia Inter OFL válida"

  printf 'PASS: artefacto verificado (%s)\n' "$(basename "$pkg_file")"
}

resolve_pkg_file() {
  if [[ -n "${PKG_FILE:-}" ]]; then
    printf '%s\n' "$PKG_FILE"
    return 0
  fi
  shopt -s nullglob
  local pkgs=("$PACKAGE_DIR"/kaku-board-*.pkg.tar.zst)
  shopt -u nullglob
  if (( ${#pkgs[@]} > 1 )); then
    die "se encontraron múltiples paquetes .pkg.tar.zst (${pkgs[*]}): debe producirse exactamente uno"
  elif (( ${#pkgs[@]} == 1 )); then
    printf '%s\n' "${pkgs[0]}"
  fi
}

main() {
  test_metadata_and_srcinfo_contract
  test_no_workstation_hardcoding
  test_update_package_compatibility
  test_package_function_staging

  local pkg_file
  pkg_file="$(resolve_pkg_file || true)"
  if [[ -n "$pkg_file" ]]; then
    verify_built_pkg_artifact "$pkg_file"
  fi

  printf 'PASS: contrato de empaquetado kaku-board\n'
}

main "$@"
