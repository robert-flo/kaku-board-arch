# AGENTS.md

Hijo `-arch` de [pj-template-arch](https://github.com/robert-flo/pj-template-arch) en modo
dependencia: `paquete.yml` declara el paquete (`kaku-board`, fuente `robert-flo/kaku-board`,
canal `stable`) y el SHA de la plantilla (`template_ref`).

## Qué es propio y qué se genera

Este repo escribe a mano solo sus 6 piezas propias: `paquete.yml`, `PKGBUILD`, `.SRCINFO`,
`tests/`, `README.md` y `AGENTS.md`. La plantilla genera y versiona: `Makefile`, `pa`,
`.gitignore`, `scripts/` y `.github/workflows/` (`update-upstream.yml`, `ci.yml` y el caller
`pj-template.yml`). Los archivos generados no se editan a mano: `./pa` los regenera y el PR de
sync de `pj-template-arch` los mantiene al día.

## Reglas del paquete

- Mantener el paquete genérico: nunca fijar ni hardcodear rutas de base de datos ni variables
  específicas de una estación de trabajo.
- Compilar siempre en modo release bloqueado (`cargo build --release --locked`) desde el tarball
  del tag estable con `sha256sums` verificado en formato multilínea (compatible con
  `scripts/update_package.sh`).
- Empaquetar invocando `linux/install.sh` con `DESTDIR="${pkgdir}" PREFIX=/usr` e instalar las
  licencias `LICENSE` (MIT) e `Inter-LICENSE.txt` (OFL-1.1) bajo
  `/usr/share/licenses/${pkgname}/`.
- Sin commits directos a `main`: worktree con `ravn-wt`, PR con squash y `--match-head-commit`,
  identidad `Roberto Flores <25asab015@ujmd.edu.sv>`, sin trailers `Co-authored-by` ni atribución
  a agentes.

## Comandos

- `./pa`: trae la plantilla al SHA de `template_ref` y regenera los archivos gestionados.
- `./pa check` / `make check`: genera y valida sin deriva (`bash -n`, `shellcheck`, `.SRCINFO`).
- `./pa sync` / `make sync`: sube `template_ref` al último `main` de `pj-template-arch`.
- `./pa listo` / `make listo`: `git pull --rebase --autostash`, regenera y verifica.
- `bash tests/test-contrato-empaquetado.sh`: valida el contrato de empaquetado (y el artefacto
  `.pkg.tar.zst` cuando está presente o se pasa `PKG_FILE`).
- `makepkg --cleanbuild --force`: construye el paquete Arch `.pkg.tar.zst` en local.
