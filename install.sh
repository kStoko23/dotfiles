#!/usr/bin/env bash
# Bootstrap WSL2 / Ubuntu from this dotfiles repo.
# Safe to run multiple times – skips anything that is already installed.
#
#   ./install.sh              # full install
#   ./install.sh --no-docker  # skip Docker
#   ./install.sh --links-only # symlinks only (stow)

set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP_DIR="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
STOW_PACKAGES=(zsh git tmux mise)

WITH_DOCKER=1
LINKS_ONLY=0
for arg in "$@"; do
  case "$arg" in
    --no-docker)  WITH_DOCKER=0 ;;
    --links-only) LINKS_ONLY=1 ;;
    -h|--help)    sed -n '2,8p' "$0"; exit 0 ;;
    *) echo "Unknown option: $arg"; exit 1 ;;
  esac
done

info() { printf '\n\033[1;34m==>\033[0m %s\n' "$*"; }
ok()   { printf '  \033[1;32m✓\033[0m %s\n' "$*"; }
warn() { printf '  \033[1;33m!\033[0m %s\n' "$*"; }
have() { command -v "$1" >/dev/null 2>&1; }

# ---------------------------------------------------------------------------
install_apt_packages() {
  info "apt packages"
  sudo apt-get update -qq
  local wanted=() missing=()
  while read -r pkg; do
    pkg="${pkg%%#*}"; pkg="${pkg//[[:space:]]/}"
    [[ -z "$pkg" ]] && continue
    if apt-cache show "$pkg" >/dev/null 2>&1; then
      wanted+=("$pkg")
    else
      missing+=("$pkg")
    fi
  done < "$DOTFILES/packages.txt"
  sudo apt-get install -y -qq "${wanted[@]}"
  ok "installed/updated ${#wanted[@]} packages"
  ((${#missing[@]})) && warn "not available in this Ubuntu release: ${missing[*]}"
  return 0
}

install_oh_my_zsh() {
  info "oh-my-zsh + plugins"
  if [[ ! -d "$HOME/.oh-my-zsh" ]]; then
    RUNZSH=no CHSH=no KEEP_ZSHRC=yes sh -c \
      "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended
    ok "oh-my-zsh installed"
  else
    ok "oh-my-zsh already present"
  fi

  local custom="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/plugins"
  local repo name
  for repo in zsh-users/zsh-autosuggestions zsh-users/zsh-syntax-highlighting zsh-users/zsh-completions; do
    name="${repo#*/}"
    if [[ -d "$custom/$name" ]]; then
      git -C "$custom/$name" pull -q --ff-only || true
      ok "$name updated"
    else
      git clone -q --depth 1 "https://github.com/$repo" "$custom/$name"
      ok "$name cloned"
    fi
  done
}

install_p10k() {
  info "powerlevel10k"
  local dir="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/themes/powerlevel10k"
  if [[ -d "$dir" ]]; then
    git -C "$dir" pull -q --ff-only || true
    ok "updated"
  else
    git clone -q --depth=1 https://github.com/romkatv/powerlevel10k.git "$dir"
    ok "cloned"
  fi
}

install_mise() {
  info "mise (tool version manager)"
  if have mise || [[ -x "$HOME/.local/bin/mise" ]]; then
    ok "already present"
  else
    curl -fsSL https://mise.run | sh
    ok "installed to ~/.local/bin/mise"
  fi
}

install_docker() {
  info "Docker Engine"
  if have docker; then
    ok "already present ($(docker --version))"
  else
    sudo install -m 0755 -d /etc/apt/keyrings
    curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor --yes -o /etc/apt/keyrings/docker.gpg
    # shellcheck disable=SC1091
    local codename; codename="$(. /etc/os-release && echo "$VERSION_CODENAME")"
    if ! curl -fsI "https://download.docker.com/linux/ubuntu/dists/$codename/Release" >/dev/null; then
      warn "Docker has no repo for '$codename' yet – falling back to 'noble'"
      codename=noble
    fi
    echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu $codename stable" \
      | sudo tee /etc/apt/sources.list.d/docker.list >/dev/null
    sudo apt-get update -qq
    sudo apt-get install -y -qq docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
    ok "installed"
  fi
  if ! id -nG "$USER" | grep -qw docker; then
    sudo usermod -aG docker "$USER"
    warn "added $USER to the docker group – run 'wsl --shutdown' for it to take effect"
  fi
  if have systemctl && [[ -d /run/systemd/system ]]; then
    sudo systemctl enable --now docker >/dev/null 2>&1 && ok "docker service enabled"
  else
    warn "systemd is not running – check [boot] systemd=true in /etc/wsl.conf"
  fi
}

# ---------------------------------------------------------------------------
link_dotfiles() {
  info "Symlinks (stow): ${STOW_PACKAGES[*]}"
  have stow || sudo apt-get install -y -qq stow

  local pkg file target
  for pkg in "${STOW_PACKAGES[@]}"; do
    # Move existing non-symlink files to a backup so stow doesn't report conflicts
    while IFS= read -r -d '' file; do
      target="$HOME/${file#"$DOTFILES/$pkg/"}"
      if [[ -e "$target" && ! -L "$target" ]]; then
        mkdir -p "$BACKUP_DIR/$(dirname "${target#"$HOME/"}")"
        mv "$target" "$BACKUP_DIR/${target#"$HOME/"}"
        warn "backup: ~/${target#"$HOME/"} → $BACKUP_DIR"
      fi
    done < <(find "$DOTFILES/$pkg" -type f -print0)
    stow --dir="$DOTFILES" --target="$HOME" --restow "$pkg"
    ok "$pkg"
  done
}

setup_git_local() {
  info "Git – local settings (~/.gitconfig.local, outside the repo)"
  local f="$HOME/.gitconfig.local"
  if [[ -f "$f" ]]; then
    ok "already exists – skipping"
    return
  fi
  local name email
  name="$(git config --global --get user.name 2>/dev/null || true)"
  email="$(git config --global --get user.email 2>/dev/null || true)"
  [[ -z "$name"  ]] && read -rp "  Full name for commits: " name
  [[ -z "$email" ]] && read -rp "  E-mail for commits: " email
  {
    echo "[user]"
    echo "    name = $name"
    echo "    email = $email"
  } > "$f"

  local gcm="/mnt/c/Program Files/Git/mingw64/bin/git-credential-manager.exe"
  if [[ -x "$gcm" ]]; then
    printf '[credential]\n    helper = "%s"\n' "${gcm// /\\ }" >> "$f"
    ok "Windows Git Credential Manager configured"
  else
    warn "Git Credential Manager (Git for Windows) not found – use SSH or 'gh auth login'"
  fi
  ok "wrote $f"
}

setup_wsl_conf() {
  info "/etc/wsl.conf"
  local tmp; tmp="$(mktemp)"
  sed "s/__USER__/$USER/" "$DOTFILES/wsl/wsl.conf" > "$tmp"
  if sudo cmp -s "$tmp" /etc/wsl.conf 2>/dev/null; then
    ok "unchanged"
  else
    [[ -f /etc/wsl.conf ]] && sudo cp /etc/wsl.conf "/etc/wsl.conf.bak.$(date +%s)"
    sudo install -m 0644 "$tmp" /etc/wsl.conf
    ok "updated (previous version: /etc/wsl.conf.bak.*)"
    warn "changes take effect after 'wsl --shutdown' in PowerShell"
  fi
  rm -f "$tmp"
}

setup_misc() {
  info "Misc"
  mkdir -p "$HOME/.local/bin" "$HOME/projects"
  ok "~/.local/bin and ~/projects"

  local winuser
  winuser="$(cmd.exe /c 'echo %USERNAME%' 2>/dev/null | tr -d '\r' || true)"
  if [[ -n "$winuser" && -d "/mnt/c/Users/$winuser" && ! -e "$HOME/win" ]]; then
    ln -s "/mnt/c/Users/$winuser" "$HOME/win"
    ok "~/win → /mnt/c/Users/$winuser"
  fi

  if [[ "$(getent passwd "$USER" | cut -d: -f7)" != "$(command -v zsh)" ]]; then
    sudo chsh -s "$(command -v zsh)" "$USER"
    ok "default shell: zsh"
  else
    ok "zsh is already the default shell"
  fi

  if [[ -x "$HOME/.local/bin/mise" ]]; then
    "$HOME/.local/bin/mise" install -y >/dev/null 2>&1 && ok "mise tools installed" \
      || warn "mise install failed – run 'mise install' manually"
  fi
}

# ---------------------------------------------------------------------------
main() {
  if [[ $LINKS_ONLY -eq 1 ]]; then
    link_dotfiles
    exit 0
  fi
  install_apt_packages
  install_oh_my_zsh
  install_p10k
  install_mise
  [[ $WITH_DOCKER -eq 1 ]] && install_docker
  link_dotfiles
  setup_git_local
  setup_wsl_conf
  setup_misc

  info "Done!"
  echo "  1. In PowerShell (Windows): .\\windows\\setup-windows.ps1  – copies .wslconfig and maps the network drive"
  echo "  2. In PowerShell: wsl --shutdown, then reopen Ubuntu"
  [[ -d "$BACKUP_DIR" ]] && echo "  Your previous files: $BACKUP_DIR"
  return 0
}

main
