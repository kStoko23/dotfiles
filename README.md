# dotfiles – WSL2 / Ubuntu

My WSL2 setup: zsh + oh-my-zsh + powerlevel10k, git, Docker, tmux, mise.

## Installing on a fresh system

**Windows (PowerShell):**
```powershell
wsl --install --no-distribution
wsl --install Ubuntu-24.04
```

**Ubuntu:**
```bash
sudo apt update && sudo apt install -y git
git clone https://github.com/kStoko23/dotfiles.git ~/dotfiles
~/dotfiles/install.sh
```

**Windows (PowerShell) – .wslconfig, L: drive, default terminal profile:**
```powershell
powershell -ExecutionPolicy Bypass -File \\wsl.localhost\Ubuntu-24.04\home\<login>\dotfiles\windows\setup-windows.ps1 -Distro Ubuntu-24.04
wsl --shutdown
```

## Structure

| Directory | Contents | Destination |
|---|---|---|
| `zsh/` | `.zshrc`, `.p10k.zsh` | `~/` (symlink) |
| `git/` | `.gitconfig`, `.gitignore_global` | `~/` (symlink) |
| `tmux/` | `.tmux.conf` | `~/.tmux.conf` (symlink) |
| `mise/` | global tools | `~/.config/mise/config.toml` (symlink) |
| `wsl/` | `wsl.conf` | `/etc/wsl.conf` (copied, via sudo) |
| `windows/` | `.wslconfig`, `setup-windows.ps1` | `C:\Users\<you>\` (copied) |
| `packages.txt` | apt packages | — |

Symlinks are managed with [GNU stow](https://www.gnu.org/software/stow/).

## Useful commands

```bash
./install.sh --links-only   # refresh symlinks only
./install.sh --no-docker    # skip Docker
```

Full distro backup:
```powershell
wsl --export Ubuntu-24.04 D:\Backup\ubuntu-wsl.tar
```

## Prompt (powerlevel10k)

After the first install, run `p10k configure`, then move the generated config into the repo:
```bash
mv ~/.p10k.zsh ~/dotfiles/zsh/.p10k.zsh && cd ~/dotfiles && stow --restow zsh
```
