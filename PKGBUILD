# Maintainer: Roberto Flores <25asab015@ujmd.edu.sv>

pkgname=kaku-board
pkgver=0.2.0
pkgrel=1
pkgdesc='Tablero de carriles KakuBoard (GTK 4 y núcleo Rust, GUI y CLI)'
arch=('x86_64')
url='https://github.com/robert-flo/kaku-board'
license=('MIT' 'OFL-1.1')
# !debug evita un paquete -debug extra; !lto evita inyectar -flto=auto de gcc en libsqlite3-sys (incompatible con ld.lld de Rust).
options=('!debug' '!lto')
depends=('gtk4')
makedepends=('rust' 'cargo' 'gtk4' 'pkgconf')
source=("${pkgname}-${pkgver}.tar.gz::${url}/archive/refs/tags/v${pkgver}.tar.gz")
sha256sums=(
  '09c8aabce7cd2173c687610acd38b4bb1b4a234110f8fbff09a72c291de2f28b'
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
