#!/bin/bash
# Installa il pacchetto e controlla che tmux, vim, zsh, semafori e barra funzionino. Solo in un container usa e getta:
#   docker run --rm -v "$PWD:/repo:ro" debian:trixie-slim bash /repo/prova/prova.sh
set -euo pipefail
if [ ! -e /.dockerenv ]; then echo "Va lanciato in un container usa e getta." >&2; exit 1; fi
qui="$(cd "$(dirname "$0")/.." && pwd)"
[ "${SOLO_CONTROLLI:-}" = 1 ] || bash "$qui/src/barno-devtool/install.sh"

export BARNO_DEVTOOL=container TERM=xterm-256color LANG=C.UTF-8
base=/usr/local/share/barno-devtool
temp="$(mktemp -d)"
errori=0
# uguale <cosa> <atteso> <trovato>
uguale() {
  if [ "$2" = "$3" ]; then echo "OK      $1"; else echo "ERRORE  $1: atteso '$2', trovato '$3'"; errori=$((errori + 1)); fi
}

# ── tmux e semafori ──────────────────────────────────────────────────────────
t() { tmux -L prova "$@"; }
trap 't kill-server 2>/dev/null || true; rm -rf "$temp"' EXIT
t -f /dev/null new-session -d 'sleep 120'
uguale "tmux.conf senza errori" "" "$(t source-file /etc/tmux.conf 2>&1 || echo "uscita diversa da 0")"
uguale "prefisso da container" C-b "$(t show -gv prefix)"
pannello="$(t display -p '#{pane_id}')"
for stato in lavora attende finito; do
  echo '{"cwd":"/tmp"}' | TMUX="$(t display -p '#{socket_path},#{pid},0')" TMUX_PANE="$pannello" "$base/tmux-stato.sh" "$stato"
  uguale "semaforo $stato" "$stato" "$(t show -pqv -t "$pannello" @stato)"
done

# ── vim ──────────────────────────────────────────────────────────────────────
timeout 20 vim --not-a-term -u /etc/vim/vimrc -c "call writefile([g:colors_name, v:errmsg], '$temp/vim')" -c 'qa!' >/dev/null 2>&1 </dev/null || true
uguale "vim: tema, senza errori" "catppuccin_mocha|" "$(paste -sd'|' "$temp/vim" 2>/dev/null)"

echo 'echo ciao' >"$temp/riga.sh"
timeout 20 vim --not-a-term -u /etc/vim/vimrc -c 'normal gcc' -c 'wq' "$temp/riga.sh" >/dev/null 2>&1 </dev/null || true
uguale "vim: gcc commenta" "# echo ciao" "$(cat "$temp/riga.sh")"

# ── zsh ──────────────────────────────────────────────────────────────────────
touch "$temp/.zshrc"
# "script" dà a zsh un terminale: senza, il prompt non si carica come nell'uso vero.
ZDOTDIR="$temp" timeout 30 script -qec "zsh -ic 'print -r -- \${+functions[p10k]}\${+functions[_zsh_autosuggest_start]}\${+functions[_zsh_highlight]} >$temp/zsh'" "$temp/uscita" >/dev/null 2>&1 </dev/null || true
uguale "zsh: prompt, suggerimenti, colori" 111 "$(cat "$temp/zsh" 2>/dev/null)"
uguale "zsh: nessun errore all'avvio" "" "$(grep -iE 'error|not found|no such file' "$temp/uscita" || true)"

# ── Barra di Claude ──────────────────────────────────────────────────────────
git init -q -b ramo-prova "$temp/progetto"
barra="$(jq -nc --arg d "$temp/progetto" '{model:{display_name:"Modello"},effort:{level:"high"},context_window:{used_percentage:42,context_window_size:200000},workspace:{current_dir:$d},session_id:"prova"}' |
  COLUMNS=120 TMPDIR="$temp" "$base/statusline.sh" | sed 's/\x1b\[[0-9;]*m//g')"
uguale "barra di Claude" "Modello [high] │ ━━━━────── 42% 200k │ ⎇ ramo-prova" "$barra"

[ "$errori" = 0 ] || { echo "$errori controlli falliti." >&2; exit 1; }
echo "Tutto a posto."
