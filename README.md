# kaku-board-arch

Paquete Arch de [`kaku-board`](https://github.com/robert-flo/kaku-board) (marca **革 | kaku**):
compila la aplicación Linux (GTK 4 y núcleo Rust) desde el tarball inmutable de cada tag estable
y la instala a nivel de sistema para uso multiusuario (GUI y CLI).

## Qué instala

- Binario GUI/CLI: `/usr/bin/kaku-board`
- Entrada de escritorio: `/usr/share/applications/io.github.kaku.Board.desktop`
  (`Exec=/usr/bin/kaku-board`, `Icon=io.github.kaku.Board`, `StartupWMClass=io.github.kaku.Board`)
- Íconos hicolor:
  - `/usr/share/icons/hicolor/256x256/apps/io.github.kaku.Board.png`
  - `/usr/share/icons/hicolor/48x48/apps/io.github.kaku.Board.png`
- Licencias:
  - `/usr/share/licenses/kaku-board/LICENSE` (MIT)
  - `/usr/share/licenses/kaku-board/Inter-LICENSE.txt` (SIL Open Font License 1.1)

El paquete se mantiene genérico y no fija rutas de base de datos ni variables específicas de una
estación de trabajo.

## Dependencias

- Runtime (`depends`): `gtk4`
- Compilación (`makedepends`): `rust`, `cargo`, `gtk4`, `pkgconf`

## Fuente y actualización automática

Este repo es un hijo en modo dependencia de
[`robert-flo/pj-template-arch`](https://github.com/robert-flo/pj-template-arch) (`paquete.yml`
apunta a `robert-flo/kaku-board`, canal `stable`):

1. `PKGBUILD` descarga el tarball del tag estable
   (`https://github.com/robert-flo/kaku-board/archive/refs/tags/v${pkgver}.tar.gz`) y verifica su
   `sha256sums`.
2. El cron diario de `.github/workflows/update-upstream.yml` compara el último tag estable contra
   `PKGBUILD`, actualiza `pkgver`/`sha256sums`, regenera `.SRCINFO`, instala `makedepends`,
   compila, prueba la instalación y, si hubo cambio, publica el paquete firmado en el canal
   `stable` de `[omarchy-personal]`.
3. En local: `make update-upstream` corre la comprobación y el bump sin compilar ni commitear.

## Compilar e instalar en local

```bash
makepkg --cleanbuild --force
```

Para instalar desde el paquete construido en local:

```bash
makepkg -si
```

## Validar

```bash
./pa check
bash tests/test-contrato-empaquetado.sh
```

Si ya construiste un `.pkg.tar.zst`, podés verificar el artefacto empaquetado de punta a punta:

```bash
PKG_FILE=./kaku-board-0.1.0-1-x86_64.pkg.tar.zst bash tests/test-contrato-empaquetado.sh
```
