# Enable Powerlevel10k instant prompt. Should stay close to the top of ~/.zshrc.
# Initialization code that may require console input (password prompts, [y/n]
# confirmations, etc.) must go above this block; everything else may go below.
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

# ~/.zshrc – zarządzane przez ~/dotfiles (zmiany commituj tam).
# Rzeczy prywatne / specyficzne dla maszyny wrzucaj do ~/.zshrc.local (poza repo).

# --- PATH -------------------------------------------------------------------
export PATH="$HOME/.local/bin:$PATH"

# --- oh-my-zsh --------------------------------------------------------------
export ZSH="$HOME/.oh-my-zsh"
ZSH_THEME="powerlevel10k/powerlevel10k"
zstyle ':omz:update' mode reminder

zstyle :omz:plugins:ssh-agent identities id_ed25519
zstyle :omz:plugins:ssh-agent lazy yes

plugins=(
  git
  ssh-agent
  docker
  docker-compose
  fzf
  sudo                          # 2x Esc dopisuje sudo do poprzedniej komendy
  dotnet
  zsh-autosuggestions
  zsh-syntax-highlighting       # musi być ostatni
)

# dodatkowe uzupełnienia (zsh-completions)
fpath+=("${ZSH_CUSTOM:-$ZSH/custom}/plugins/zsh-completions/src")

source "$ZSH/oh-my-zsh.sh"

# --- Historia ---------------------------------------------------------------
HISTFILE="$HOME/.zsh_history"
HISTSIZE=100000
SAVEHIST=100000
setopt SHARE_HISTORY HIST_IGNORE_ALL_DUPS HIST_IGNORE_SPACE HIST_REDUCE_BLANKS

# --- Edytor -----------------------------------------------------------------
if command -v code >/dev/null 2>&1; then
  export EDITOR="code --wait"
else
  export EDITOR="nano"
fi
export VISUAL="$EDITOR"

# --- Aliasy -----------------------------------------------------------------
# Ubuntu nazywa te binarki inaczej
command -v batcat >/dev/null && alias bat='batcat'
command -v fdfind >/dev/null && alias fd='fdfind'

if command -v eza >/dev/null; then
  alias ls='eza --group-directories-first --icons=auto'
  alias ll='eza -lah --group-directories-first --icons=auto --git'
  alias lt='eza --tree --level=2 --icons=auto'
else
  alias ll='ls -lah'
fi

alias ..='cd ..'
alias ...='cd ../..'
alias reload='exec zsh'
alias zshrc='$EDITOR ~/dotfiles/zsh/.zshrc'
alias dots='cd ~/dotfiles'
alias p='cd ~/projects'

# Docker
alias d='docker'
alias dc='docker compose'
alias dps='docker ps --format "table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}"'
alias dprune='docker system prune -af --volumes'

# Git (oprócz aliasów z pluginu git: gst, gco, gp, gl...)
alias lg='lazygit'

# Windows
alias open='explorer.exe'       # open .  → otwiera katalog w Eksploratorze
alias clip='clip.exe'           # echo coś | clip → schowek Windowsa
command -v wslview >/dev/null && alias xdg-open='wslview'

# --- fzf --------------------------------------------------------------------
if command -v fdfind >/dev/null; then
  export FZF_DEFAULT_COMMAND='fdfind --type f --hidden --exclude .git'
  export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
  export FZF_ALT_C_COMMAND='fdfind --type d --hidden --exclude .git'
fi
export FZF_DEFAULT_OPTS='--height 40% --layout=reverse --border'

# --- Narzędzia (ładowane tylko, jeśli są zainstalowane) ---------------------
command -v mise     >/dev/null && eval "$(mise activate zsh)"
command -v zoxide   >/dev/null && eval "$(zoxide init zsh)"

# --- Funkcje ----------------------------------------------------------------
# mkcd katalog → utwórz i wejdź
mkcd() { mkdir -p "$1" && cd "$1"; }

# winpath / linpath – konwersja ścieżek między systemami
winpath() { wslpath -w "${1:-.}"; }
linpath() { wslpath -u "$1"; }

# --- Lokalne nadpisania -----------------------------------------------------
[[ -f "$HOME/.zshrc.local" ]] && source "$HOME/.zshrc.local"
eval "$(/home/kuba/.local/bin/mise activate zsh)"

# To customize prompt, run `p10k configure` or edit ~/.p10k.zsh.
[[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh
