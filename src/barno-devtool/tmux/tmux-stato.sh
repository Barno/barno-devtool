#!/bin/bash
# Chiamato dagli hook di Claude Code: scrive nel pannello tmux cosa sta facendo l'agente.
# Uso: tmux-stato.sh inizio|lavora|attende|finito|sub+|sub-|via   (il JSON dell'hook arriva da stdin)
# Non deve mai bloccare Claude: fuori da tmux non fa nulla ed esce sempre con 0.
# Solo programmi di sistema: un jq o un tmux messo da un agente in ~/.local/bin non deve partire a ogni hook.
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
[ -n "${TMUX:-}" ] && [ -n "${TMUX_PANE:-}" ] || exit 0
P=$TMUX_PANE
evento=${1:-}
leggi() { tmux show -pqv -t "$P" "$1" 2>/dev/null; }
scrivi() { [ "$(leggi "$1")" = "$2" ] || tmux set -p -t "$P" "$1" "$2" 2>/dev/null; }

{ IFS= read -r agente; IFS= read -r cartella; } < <(jq -r '(.agent_id // ""), (.cwd // "")' 2>/dev/null)

# Un file per ogni subagent acceso: più hook insieme non si pestano i piedi.
registro="/tmp/tmux-stato-$(id -u)/${P#%}"
conta() { scrivi @sub "$(find "$registro" -type f 2>/dev/null | wc -l | tr -d ' ')"; }

case "$evento" in
  via) rm -rf "$registro"; for o in @stato @nome @sub @wt @colore; do tmux set -pu -t "$P" "$o" 2>/dev/null; done; exit 0 ;;
  sub+) [ -n "$agente" ] && mkdir -p "$registro" && : >"$registro/${agente//\//_}"; conta; exit 0 ;;
  sub-) [ -n "$agente" ] && rm -f "$registro/${agente//\//_}"; conta; exit 0 ;;
  inizio) rm -rf "$registro"; conta; stato=finito ;;
  # Gli strumenti usati da un subagent non dicono nulla sull'agente principale.
  lavora) [ -n "$agente" ] && exit 0; stato=lavora ;;
  attende|finito) stato=$evento ;;
  *) exit 0 ;;
esac

case "$cartella" in
  */.claude/worktrees/*) wt=${cartella#*/.claude/worktrees/}; scrivi @wt "${wt%%/*}" ;;
  ?*) scrivi @wt "" ;;
esac

prima=$(leggi @stato)
[ "$prima" = "$stato" ] && exit 0
scrivi @stato "$stato"
# Creando un teammate, Claude Code cambia formato e colori dei bordi: si torna a quelli di tmux.conf.
tmux set -pu -t "$P" pane-border-format 2>/dev/null
tmux set -wu -t "$P" pane-border-style 2>/dev/null
tmux set -wu -t "$P" pane-active-border-style 2>/dev/null

# Un teammate ha il nome tra gli argomenti del processo claude che ha lanciato l'hook.
nome=$(leggi @nome)
pid=$PPID
while [ -z "$nome" ] && [ "${pid:-0}" -gt 1 ]; do
  nome=$(tr '\0' '\n' <"/proc/$pid/cmdline" 2>/dev/null | grep -xA1 -e '--agent-name' | sed -n 2p)
  pid=$(awk '/^PPid:/ {print $2}' "/proc/$pid/status" 2>/dev/null)
done
[ -n "$nome" ] && scrivi @nome "$nome"

# Bordo verde per il Claude principale; per i teammate un colore che dipende dal numero del pannello.
colori=('#cba6f7' '#f9e2af' '#74c7ec' '#f5c2e7' '#94e2d5' '#b4befe' '#f2cdcd')
if [ -n "$nome" ]; then scrivi @colore "${colori[${P#%} % ${#colori[@]}]}"; else scrivi @colore '#a6e3a1'; fi

# Avviso nella barra, solo se il pannello non è quello che si sta guardando.
if [ "$(tmux display -p -t "$P" '#{&&:#{pane_active},#{window_active}}' 2>/dev/null)" = 0 ]; then
  # -l: testo così com'è. Senza, tmux eseguirebbe un "#(comando)" scritto nel nome o nel titolo del pannello.
  chi=${nome:-$(tmux display -p -t "$P" '#{pane_title}' 2>/dev/null)}
  case "$stato" in
    attende) tmux display -l -d 4000 -t "$P" " $chi aspetta te " 2>/dev/null ;;
    finito) [ "$prima" = lavora ] && tmux display -l -d 3000 -t "$P" " $chi ha finito " 2>/dev/null ;;
  esac
fi
exit 0
