#!/usr/bin/env bash
# Barra di stato compatta di Claude Code. Nei container la attiva barra.json; altrove si copia in ~/.claude/statusline.sh.
#   Principale: una riga con modello ed effort, contesto usato e sua dimensione, ramo; limiti 5h/7g solo da 80% in su.
#   Teammate in un pannello tmux: il tipo di agente (nome e stato sono sul bordo); da 70% in su, il contesto.
# Vale per Mac, WSL e container: solo sintassi di bash 3.2. Serve jq.

SOGLIA_CTX=70      # giallo, e visibile nei teammate; rosso da 90
SOGLIA_LIMITI=80
CACHE_SECONDI=5    # ogni quanto si richiede il ramo a git

RST=$'\033[0m'; GRIGIO=$'\033[90m'; CIANO=$'\033[36m'
VERDE=$'\033[32m'; GIALLO=$'\033[33m'; ROSSO=$'\033[31m'; VIOLA=$'\033[35m'

command -v jq >/dev/null 2>&1 || { printf 'statusline: manca jq'; exit 0; }

{
  IFS= read -r modello; IFS= read -r pct; IFS= read -r cartella; IFS= read -r ramo_wt
  IFS= read -r sessione; IFS= read -r lim5; IFS= read -r lim7; IFS= read -r tipo
  IFS= read -r dim; IFS= read -r effort
} < <(jq -r '
  def intero: if type == "number" then ([0, ([., 999] | min)] | max | floor) else "" end;
  [ (.model.display_name // "" | sub(" *\\(.*\\)$"; "")),
    (.context_window.used_percentage | intero),
    (.workspace.current_dir // .cwd // ""),
    (.worktree.branch // ""),
    (.session_id // "" | gsub("[^A-Za-z0-9-]"; "")),
    (.rate_limits.five_hour.used_percentage | intero),
    (.rate_limits.seven_day.used_percentage | intero),
    (.agent.name // ""),
    (.context_window.context_window_size | if type != "number" or . < 1000 or . > 99999999 then ""
      elif . >= 1000000 then "\(. / 100000 | floor / 10)M" else "\(. / 1000 | floor)k" end),
    (.effort.level? // "" | tostring | gsub("[^a-z]"; ""))
  ] | .[] | tostring | gsub("[[:cntrl:]]"; " ")' 2>/dev/null)

colore=$VERDE
[ "${pct:-0}" -ge "$SOGLIA_CTX" ] && colore=$GIALLO
[ "${pct:-0}" -ge 90 ] && colore=$ROSSO

# @nome lo scrive tmux-stato.sh solo nei pannelli dei teammate: se c'è, il nome è già sul bordo.
if [ -n "${TMUX:-}" ] && [ -n "${TMUX_PANE:-}" ] &&
  [ -n "$(tmux show -pqv -t "$TMUX_PANE" @nome 2>/dev/null)" ]; then
  # Il tipo è il nome del file in .claude/agents/; general-purpose vuol dire nessun ruolo.
  [ -n "$tipo" ] && printf '%s⚙ %s%s ' "$GIALLO" "$tipo" "$RST"
  [ "${pct:-0}" -ge "$SOGLIA_CTX" ] && printf '%sctx %s%%%s' "$colore" "$pct" "$RST"
  exit 0
fi

# Ramo, con * se ci sono modifiche. Una cache per sessione: progetti diversi non si mescolano.
# Il progetto può essere ostile: nella sua configurazione git ci possono essere comandi da eseguire.
# Si spengono hook, fsmonitor, repository bare nascosti in una cartella e lo scaricamento di oggetti mancanti.
# I filtri li esclude senza_filtri.
chiedi_git() {
  GIT_ALLOW_PROTOCOL=none GIT_NO_LAZY_FETCH=1 git -C "$cartella" -c core.hooksPath=/dev/null \
    -c core.fsmonitor=false -c safe.bareRepository=explicit "$@" 2>/dev/null
}
# Vero se il progetto non definisce filtri suoi, che "git diff" eseguirebbe. Nel dubbio, falso.
senza_filtri() {
  local filtri
  filtri=$(chiedi_git config --show-scope --includes --name-only --get-regexp '^(filter|lfs\.extension)\.')
  case $? in
    0) ! printf '%s\n' "$filtri" | grep -qE '^(local|worktree)' ;;
    1) return 0 ;;
    *) return 1 ;;
  esac
}
ramo=''; sporco=''
if [ -n "$cartella" ] && [ -d "$cartella" ]; then
  cache="${TMPDIR:-/tmp}/claude-statusline-$(id -u)-${sessione:-senza-id}"
  # Solo un file normale: un collegamento farebbe sovrascrivere un altro file.
  if [ -L "$cache" ] || { [ -e "$cache" ] && [ ! -f "$cache" ]; }; then cache=''; fi
  ora=$(date +%s); quando=0; dove=''
  [ -n "$cache" ] && [ -f "$cache" ] && {
    IFS= read -r quando; IFS= read -r dove; IFS= read -r ramo; IFS= read -r sporco
  } <"$cache"
  case "$quando" in ''|*[!0-9]*) quando=0 ;; esac
  if [ "$dove" != "$cartella" ] || [ $((ora - 10#$quando)) -ge "$CACHE_SECONDI" ]; then
    export GIT_OPTIONAL_LOCKS=0
    sporco=''
    ramo=$(chiedi_git symbolic-ref --short -q HEAD || chiedi_git rev-parse --short HEAD)
    if [ -n "$ramo" ] && senza_filtri; then
      chiedi_git diff --quiet --no-ext-diff --no-textconv --ignore-submodules=all HEAD
      [ $? -eq 1 ] && sporco='*'
    fi
    [ -n "$cache" ] && printf '%s\n' "$ora" "$cartella" "$ramo" "$sporco" 2>/dev/null >"$cache"
  fi
fi
[ "$sporco" = '*' ] || sporco=''
# Un ramo può contenere caratteri di controllo, che il terminale interpreterebbe.
case "$ramo" in
  *[!A-Za-z0-9._/-]*) ramo=$(printf '%s' "$ramo" | jq -Rrs 'gsub("[[:cntrl:]]"; "")' 2>/dev/null) ;;
esac
ramo=${ramo_wt:-$ramo}

# Claude Code passa la larghezza in COLUMNS; 4 colonne servono ai suoi margini.
case "${COLUMNS:-}" in ''|*[!0-9]*) largo=76 ;; *) largo=$((COLUMNS - 4)) ;; esac

# Barra del contesto: 10 tacche, una ogni 10%.
piene=$(( (${pct:-0} + 5) / 10 )); [ "$piene" -gt 10 ] && piene=10
barra=''; vuota=''
for i in 1 2 3 4 5 6 7 8 9 10; do
  if [ "$i" -le "$piene" ]; then barra="${barra}━"; else vuota="${vuota}─"; fi
done
riga="${colore}${barra}${GRIGIO}${vuota} ${colore}${pct:-–}%${RST}${dim:+${GRIGIO} $dim${RST}}"
usate=$((12 + ${#pct})); [ -z "$pct" ] && usate=13
[ -n "$dim" ] && usate=$((usate + 1 + ${#dim}))
aggiungi() { # aggiungi <prima|dopo> <testo> <colore>: solo se ci sta
  [ -n "$2" ] && [ $((usate + 3 + ${#2})) -le "$largo" ] || return 0
  if [ "$1" = prima ]; then riga="$3$2${RST}${GRIGIO} │ ${RST}$riga"
  else riga="$riga${GRIGIO} │ ${RST}$3$2${RST}"; fi
  usate=$((usate + 3 + ${#2}))
}

# L'effort va tra il modello e la barra. Manca se il modello non lo prevede; se non ci sta, resta il solo modello.
if [ -n "$modello" ] && [ -n "$effort" ] && [ $((usate + 6 + ${#modello} + ${#effort})) -le "$largo" ]; then
  riga="${CIANO}${modello} ${VIOLA}[${effort}]${RST}${GRIGIO} │ ${RST}$riga"
  usate=$((usate + 6 + ${#modello} + ${#effort}))
else
  aggiungi prima "$modello" "$CIANO"
fi
limiti=''
[ "${lim5:-0}" -ge "$SOGLIA_LIMITI" ] && limiti="5h ${lim5}%"
[ "${lim7:-0}" -ge "$SOGLIA_LIMITI" ] && limiti="${limiti:+$limiti }7g ${lim7}%"
aggiungi dopo "$limiti" "$ROSSO"
# Il ramo prende lo spazio che resta: se è lungo si accorcia, sotto 6 colonne si omette.
posto=$((largo - usate - 5 - ${#sporco}))
if [ -n "$ramo" ] && [ "$posto" -ge 6 ]; then
  [ "${#ramo}" -gt "$posto" ] && ramo="${ramo:0:$((posto - 1))}…"
  aggiungi dopo "⎇ $ramo$sporco" "$GRIGIO"
fi
printf '%s' "$riga"
exit 0
