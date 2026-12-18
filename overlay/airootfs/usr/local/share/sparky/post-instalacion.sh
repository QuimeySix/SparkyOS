#!/usr/bin/env bash
# post-instalacion.sh - Deja CachyOS (KDE Plasma) listo para jugar, a gusto de Leo.
# Correr como usuario normal (no root), con internet, despues de instalar CachyOS:
#   bash post-instalacion.sh          # pregunta antes de cada bloque
#   bash post-instalacion.sh --si     # hace todo sin preguntar
# Es idempotente: se puede correr varias veces.

set -euo pipefail

SI=0; [[ "${1:-}" == "--si" ]] && SI=1
AMBAR='\033[38;5;214m'; FIN='\033[0m'
msg()  { echo -e "${AMBAR}==>${FIN} $*"; }
pregunta() { (( SI )) && return 0; read -rp "$1 [S/n] " r; [[ -z "$r" || "$r" =~ ^[sSyY] ]]; }

[[ $EUID -eq 0 ]] && { echo "Corré esto como tu usuario, no como root."; exit 1; }
command -v paru >/dev/null || { echo "Falta paru (CachyOS lo trae). Instalalo con: sudo pacman -S paru"; exit 1; }

instalar() { paru -S --needed --noconfirm "$@"; }
flat() { flatpak install -y --noninteractive flathub "$@"; }

GPU=$(lspci | grep -Ei 'vga|3d|display' || true)
es_nvidia() { grep -qi nvidia <<<"$GPU"; }
es_amd()    { grep -qE '\b(AMD|ATI)\b|Radeon' <<<"$GPU"; }

# NVIDIA (RTX 20xx en adelante): el instalador de CachyOS pone el driver abierto (nvidia-open).
if es_nvidia; then
  if lsmod | grep -q '^nouveau'; then
    msg "OJO: esta cargado nouveau, no el driver de NVIDIA. Corre 'sudo chwd -a' y reinicia antes de jugar."
  elif ! lsmod | grep -q '^nvidia'; then
    msg "OJO: no veo el driver de NVIDIA cargado. Corre 'sudo chwd -a' y reinicia."
  fi
fi

# 0. Snapshot de seguridad ---------------------------------------------------
if command -v snapper >/dev/null; then
  msg "Snapshot Btrfs antes de empezar (se puede volver desde el menu de arranque)"
  sudo snapper -c root create -d "antes de post-instalacion" || true
fi

# 1. Sistema al dia ----------------------------------------------------------
msg "Actualizando el sistema"
sudo pacman -Syu --noconfirm

# 2. Gaming ------------------------------------------------------------------
if pregunta "Instalar paquetes de gaming (Steam, Proton-CachyOS, Heroic, Lutris, Faugus, MangoHud, Gamescope)?"; then
  instalar cachyos-gaming-meta cachyos-gaming-applications umu-launcher
  instalar lact vkbasalt lib32-vkbasalt game-devices-udev || msg "Algun extra de gaming no se pudo instalar; revisa arriba"
  sudo systemctl enable --now lactd || true

  # Joystick Xbox por Bluetooth (opcional, compila un modulo)
  if pregunta "  Usas joystick de Xbox por Bluetooth? (instala xpadneo)"; then
    instalar xpadneo-dkms || msg "xpadneo fallo; no es critico"
  fi

  msg "Cache de shaders grande (menos tirones la primera vez que jugas)"
  mkdir -p ~/.config/environment.d
  {
    echo "# Generado por post-instalacion.sh"
    es_nvidia && printf '%s\n' "__GL_SHADER_DISK_CACHE_SIZE=12000000000" \
                                "__GL_SHADER_DISK_CACHE_SKIP_CLEANUP=1" \
                                "PROTON_ENABLE_NVAPI=1"
    es_amd    && echo "MESA_SHADER_CACHE_MAX_SIZE=12G"
    true
  } > ~/.config/environment.d/gaming.conf
fi

# 3. Apps (reemplazos de Windows) --------------------------------------------
if pregunta "Instalar apps: Vesktop, ProtonPlus, Bottles, GPU Screen Recorder, OBS, Ludusavi, OnlyOffice, Krita?"; then
  instalar flatpak
  flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
  flat dev.vencord.Vesktop com.vysp3r.ProtonPlus com.usebottles.bottles \
       com.dec05eba.gpu_screen_recorder com.obsproject.Studio \
       com.github.mtkennerly.ludusavi org.onlyoffice.desktopeditors org.kde.krita
  instalar kate ark dolphin btop fastfetch yazi git
fi

# 4. Estilo minimalista ------------------------------------------------------
if pregunta "Aplicar estilo minimalista oscuro (Breeze oscuro, acento ambar, Papirus, Inter)?"; then
  instalar papirus-icon-theme inter-font ttf-jetbrains-mono-nerd ghostty starship fish
  plasma-apply-colorscheme BreezeDark || true
  [[ -x /usr/lib/plasma-changeicons ]] && /usr/lib/plasma-changeicons Papirus-Dark || true
  kwriteconfig6 --file kdeglobals --group General --key AccentColor "245,158,11"
  kwriteconfig6 --file kdeglobals --group General --key font "Inter,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
  kwriteconfig6 --file kdeglobals --group General --key fixed "JetBrainsMono Nerd Font,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
  # Shell: fish + starship
  mkdir -p ~/.config/fish
  grep -q 'starship init fish' ~/.config/fish/config.fish 2>/dev/null || \
    echo 'starship init fish | source' >> ~/.config/fish/config.fish
  [[ "$(getent passwd "$USER" | cut -d: -f7)" == */fish ]] || chsh -s /usr/bin/fish
  FONDO=/usr/local/share/sparky/fondo-sparky.png
  [[ -f "$FONDO" ]] || FONDO="$(dirname "$0")/sparky-os/overlay/airootfs/usr/local/share/sparky/fondo-sparky.png"
  [[ -f "$FONDO" ]] && { plasma-apply-wallpaperimage "$FONDO" || true; }
  msg "El tema termina de verse al cerrar sesion y volver a entrar"
fi

# 5. Claude ------------------------------------------------------------------
if pregunta "Instalar Claude Code (CLI oficial) y crear ~/CLAUDE.md?"; then
  command -v claude >/dev/null || curl -fsSL https://claude.ai/install.sh | bash

  cat > ~/CLAUDE.md <<EOF
# Este sistema

- Dueño: Leo. Habla español rioplatense (voseo).
- Distro: CachyOS (base Arch), KDE Plasma en Wayland, Btrfs con snapshots (snapper + Limine).
- Paquetes: usar \`paru -S --needed\` (repos + AUR). Flatpak para apps de escritorio.
- Uso: gaming primero. Steam + Proton-CachyOS, GE-Proton via ProtonPlus, Heroic, Lutris, Faugus.
- Antes de cambios grandes al sistema: \`sudo snapper -c root create -d "motivo"\`.
- Configuracion versionada en ~/dotfiles (git): commitear cada cambio con un mensaje claro.

## Hardware (detectado $(date +%F))
- CPU: $(grep -m1 'model name' /proc/cpuinfo | cut -d: -f2 | xargs)
- GPU: $(echo "$GPU" | cut -d: -f3 | xargs)
- RAM: $(free -h | awk '/Mem:/{print $2}')
EOF

  mkdir -p ~/dotfiles
  if [[ ! -d ~/dotfiles/.git ]]; then
    git -C ~/dotfiles init -q
    cp -r ~/.config/environment.d ~/.config/fish ~/dotfiles/ 2>/dev/null || true
    cp ~/CLAUDE.md ~/dotfiles/
    git -C ~/dotfiles add -A
    git -C ~/dotfiles -c user.name=Leo -c user.email=leo@localhost commit -qm "Estado inicial" || true
  fi
fi

mkdir -p ~/.local/state/sparky && touch ~/.local/state/sparky/listo
msg "Listo. Reinicia para que todo quede aplicado."
msg "Tips: en Steam > Ajustes > Compatibilidad, activa Proton-CachyOS para todos los juegos."
msg "      Opciones de lanzamiento utiles: 'game-performance %command%' y 'mangohud %command%'."
