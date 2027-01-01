#!/bin/bash
# Installa barno-devtool in un devcontainer Debian o Ubuntu. Lo lancia da root la build del devcontainer.
# I file vanno in percorsi di sistema, di root: valgono per ogni utente e un agente non root non li può cambiare.
set -euo pipefail
cd "$(dirname "$0")"

if [ "$(id -u)" != 0 ]; then
  echo "barno-devtool: va eseguito da root, durante la build." >&2
  exit 1
fi
if ! command -v apt-get >/dev/null; then
  echo "barno-devtool: servono Debian o Ubuntu (manca apt-get)." >&2
  exit 1
fi

# Le opzioni della Feature arrivano come variabili in maiuscolo.
semafori="${SEMAFORI:-true}"
barra="${BARRA:-true}"
zsh="${ZSH:-true}"
base=/usr/local/share/barno-devtool

pacchetti=(ca-certificates git jq ncurses-bin procps tmux vim)
[ "$zsh" = true ] && pacchetti+=(curl fzf zsh)
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends "${pacchetti[@]}"
rm -rf /var/lib/apt/lists/*

# scarica_plugin <elenco> <cartella>: plugin a commit fissi, così all'avvio non serve la rete.
scarica_plugin() {
  local repo commit dir
  mkdir -p "$2"
  while IFS=@ read -r repo commit; do
    [ -n "$repo" ] || continue
    dir="$2/${repo//\//-}"
    rm -rf "$dir"
    git init -q "$dir"
    git -C "$dir" fetch -q --depth 1 "https://github.com/$repo" "$commit"
    git -C "$dir" checkout -q FETCH_HEAD
    rm -rf "$dir/.git"
  done <"$1"
  chmod -R a+rX "$2"
}

# ── vim ──────────────────────────────────────────────────────────────────────
scarica_plugin vim/plugin.txt /usr/share/vim/vimfiles/pack/barno-devtool/start
install -D -m 644 vim/vimrc.vim /etc/vim/vimrc.local

# ── tmux ─────────────────────────────────────────────────────────────────────
install -D -m 644 tmux/tmux.conf /etc/tmux.conf
if [ "$semafori" = true ]; then
  install -D -m 755 tmux/tmux-stato.sh "$base/tmux-stato.sh"
  # Un file a parte: non tocca un managed-settings.json già presente.
  install -D -m 644 claude/semafori.json /etc/claude-code/managed-settings.d/barno-devtool.json
fi

# ── Barra di stato di Claude ─────────────────────────────────────────────────
if [ "$barra" = true ]; then
  install -D -m 755 claude/statusline.sh "$base/statusline.sh"
  # Le impostazioni gestite vincono su quelle personali: la barra è la stessa in ogni container.
  install -D -m 644 claude/barra.json /etc/claude-code/managed-settings.d/barno-devtool-barra.json
fi

# ── zsh ──────────────────────────────────────────────────────────────────────
if [ "$zsh" = true ]; then
  scarica_plugin zsh/plugin.txt "$base/zsh/plugin"
  install -D -m 644 zsh/zshrc.zsh "$base/zsh/zshrc.zsh"
  # Il programma che calcola lo stato git del prompt si scarica ora (con controllo SHA256), non al primo avvio.
  gitstatus="$base/zsh/plugin/romkatv-powerlevel10k/gitstatus"
  GITSTATUS_CACHE_DIR="$gitstatus/usrbin" "$gitstatus/install"
  chmod -R a+rX "$gitstatus"
  # Una riga in coda: le impostazioni di Debian (tasti, sudo) restano.
  riga="source $base/zsh/zshrc.zsh"
  mkdir -p /etc/zsh
  grep -qxF "$riga" /etc/zsh/zshrc 2>/dev/null || echo "$riga" >>/etc/zsh/zshrc
  # zsh senza .zshrc avvia la procedura guidata per i nuovi utenti: un file vuoto la evita.
  casa="${_REMOTE_USER_HOME:-}"
  if [ -n "$casa" ] && [ -d "$casa" ] && [ ! -e "$casa/.zshrc" ]; then
    install -m 644 -o "$_REMOTE_USER" -g "$(id -gn "$_REMOTE_USER")" /dev/null "$casa/.zshrc"
  fi
fi
