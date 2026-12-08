# Maintainer: Roberto Flores <25asab015@ujmd.edu.sv>

pkgname=kaku-board
pkgver=0.1.0
pkgrel=2
pkgdesc='Tablero de carriles KakuBoard (GTK 4 y núcleo Rust, GUI y CLI)'
arch=('x86_64')
url='https://github.com/kaku-app/kaku-board'
license=('MIT' 'OFL-1.1')
# !debug evita un paquete -debug extra; !lto evita inyectar -flto=auto de gcc en libsqlite3-sys (incompatible con ld.lld de Rust).
options=('!debug' '!lto')
depends=('gtk4')
makedepends=('rust' 'cargo' 'gtk4' 'pkgconf')
source=("${pkgname}-${pkgver}.tar.gz::${url}/archive/refs/tags/v${pkgver}.tar.gz")
sha256sums=(
  'b5a2f7fb7abf05d340595fe20642ea3704d126616decbc15465b28605484a101'
)

build() {
  cd "${srcdir}/${pkgname}-${pkgver}/linux"
  CARGO_TARGET_DIR=target cargo build --release --locked
}

package() {
  local source_dir="${srcdir}/${pkgname}-${pkgver}"

  CARGO_TARGET_DIR=target DESTDIR="${pkgdir}" PREFIX=/usr sh "${source_dir}/linux/install.sh"
  install -Dm644 "${source_dir}/LICENSE" \
    "${pkgdir}/usr/share/licenses/${pkgname}/LICENSE"
  install -Dm644 "${source_dir}/linux/fonts/Inter-LICENSE.txt" \
    "${pkgdir}/usr/share/licenses/${pkgname}/Inter-LICENSE.txt"
}
