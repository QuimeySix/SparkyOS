#!/usr/bin/env bash
# construir.sh - Compila la ISO de SparkyOS (CachyOS + kit de Leo).
# Correr dentro de Arch Linux (WSL2 o una PC con Arch/CachyOS), como usuario con sudo.
#   bash construir.sh [carpeta-de-salida]
# Necesita unos 20 GB libres y una hora aprox. La ISO queda en la carpeta de salida.

set -euo pipefail
AQUI="$(cd "$(dirname "$0")" && pwd)"
SALIDA="${1:-$AQUI/salida}"
TRABAJO="${SPARKY_TRABAJO:-$HOME/sparky-build}"      # en ext4: NO usar /mnt/c ni /mnt/d
UPSTREAM="https://github.com/CachyOS/CachyOS-Live-ISO"
UPSTREAM_REF="${UPSTREAM_REF:-03b8f5ea37907f2cd9b1752d83e1d26b5358684f}"   # receta probada; 'master' para la ultima

msg() { echo -e "\033[38;5;214m==>\033[0m $*"; }

msg "1/5 Herramientas y llaves de CachyOS"
if ! grep -q '^\[cachyos\]' /etc/pacman.conf; then
  sudo pacman-key --init
  sudo pacman-key --recv-keys F3B607488DB35A47 --keyserver keyserver.ubuntu.com
  sudo pacman-key --lsign-key F3B607488DB35A47
  sudo sed -i '/^\[core\]$/i[cachyos]\nServer = https://mirror.cachyos.org/repo/$arch/$repo\n' /etc/pacman.conf
fi
sudo pacman -Syu --noconfirm --needed archiso cachyos-keyring mkinitcpio-archiso squashfs-tools grub git

msg "2/5 Receta base de CachyOS ($UPSTREAM_REF)"
mkdir -p "$TRABAJO"
if [[ ! -d "$TRABAJO/iso/.git" ]]; then
  git clone -q "$UPSTREAM" "$TRABAJO/iso"
fi
git -C "$TRABAJO/iso" fetch -q origin
git -C "$TRABAJO/iso" checkout -q -f "$UPSTREAM_REF"
git -C "$TRABAJO/iso" clean -qfdx
P="$TRABAJO/iso/archiso"

msg "3/5 Agregando lo de SparkyOS"
cp -a "$AQUI/overlay/airootfs/." "$P/airootfs/"
sed -i \
  -e 's/^iso_label=.*/iso_label="SPARKY_$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y%m)"/' \
  -e 's/^iso_publisher=.*/iso_publisher="Leo - SparkyOS, basada en CachyOS"/' \
  -e 's/^iso_application=.*/iso_application="SparkyOS Live"/' \
  "$P/profiledef.sh"
cat >> "$P/profiledef.sh" <<'PERM'
file_permissions+=(
  ["/usr/local/bin/sparky-calamares-hook"]="0:0:755"
  ["/usr/local/bin/sparky-bienvenida"]="0:0:755"
  ["/usr/local/share/sparky/post-instalacion.sh"]="0:0:755"
)
PERM
# El instalador agrega el paso de SparkyOS justo antes de abrir Calamares
L="$P/airootfs/usr/local/bin/calamares-online.sh"
grep -q sparky-calamares-hook "$L" || \
  sed -i 's|^\(\s*\)exec pkexec-wrapper calamares|\1sudo /usr/local/bin/sparky-calamares-hook \|\| true\n&|' "$L"
grep -q sparky-calamares-hook "$L" || { echo "No pude enganchar el instalador (cambio la receta de CachyOS)"; exit 1; }
# Fondo de pantalla tambien en el live
mkdir -p "$P/airootfs/usr/share/wallpapers/Sparky/contents/images"
cp "$AQUI/overlay/airootfs/usr/local/share/sparky/fondo-sparky.png" \
   "$P/airootfs/usr/share/wallpapers/Sparky/contents/images/3840x2160.png"
printf '{"KPlugin":{"Id":"Sparky","Name":"Sparky"}}\n' > "$P/airootfs/usr/share/wallpapers/Sparky/metadata.json"

msg "4/5 Compilando (tarda: baja ~3 GB de paquetes)"
cd "$TRABAJO/iso"
# buildiso.sh espera iso_name="cachyos" y la fecha fija; por eso no se cambia el nombre ahi
export SOURCE_DATE_EPOCH="${SOURCE_DATE_EPOCH:-$(date +%s)}"
sudo --preserve-env=SOURCE_DATE_EPOCH ./buildiso.sh -p desktop -w

msg "5/5 Copiando la ISO"
mkdir -p "$SALIDA"
ISO_FINAL="sparkyos-$(date --date="@$SOURCE_DATE_EPOCH" +%Y.%m.%d)-x86_64.iso"
ORIGEN=$(ls -t out/desktop/*.iso | head -1)
cp -v "$ORIGEN" "$SALIDA/$ISO_FINAL"
( cd "$SALIDA" && sha256sum "$ISO_FINAL" > "$ISO_FINAL.sha256" )
msg "Listo: $(ls "$SALIDA"/sparkyos*.iso)"
