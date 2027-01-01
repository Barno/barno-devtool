# zsh: un solo file per i container e per l'host (Mac e WSL).
# Nei container lo carica /etc/zsh/zshrc, prima del ~/.zshrc dell'utente, che può cambiare tutto.
# I plugin stanno in plugin/, accanto a questo file, a commit fissi.
[[ -o interactive ]] || return 0
typeset -g DEVTOOL_ZSH="${${(%):-%x}:A:h}"

# ── Terminale ────────────────────────────────────────────────────────────────
# Dentro tmux il TERM giusto lo imposta tmux. Fuori, molti container partono con "xterm", a pochi colori.
[[ -z $TMUX && $TERM == xterm ]] && export TERM=xterm-256color
# Senza una lingua UTF-8 i simboli del prompt escono sbagliati.
[[ $OSTYPE == linux* && -z $LANG$LC_ALL$LC_CTYPE ]] && export LANG=C.UTF-8

# ── Tasti ────────────────────────────────────────────────────────────────────
# Con EDITOR=vim zsh partirebbe in modalità vi: qui si usano i tasti soliti (Ctrl-A, Ctrl-E, Ctrl-R).
bindkey -e
# Freccia su/giù: cerca nella cronologia ciò che inizia come il testo già scritto.
autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
bindkey '^[[A' up-line-or-beginning-search
bindkey '^[OA' up-line-or-beginning-search
bindkey '^[[B' down-line-or-beginning-search
bindkey '^[OB' down-line-or-beginning-search
# Ctrl-freccia: una parola alla volta.
bindkey '^[[1;5C' forward-word
bindkey '^[[1;5D' backward-word

# ── Cronologia ───────────────────────────────────────────────────────────────
# Un comando che inizia con uno spazio non viene salvato.
HISTFILE=~/.zsh_history
HISTSIZE=20000
SAVEHIST=20000
setopt inc_append_history extended_history hist_ignore_all_dups hist_ignore_space hist_reduce_blanks

# ── Colori e completamento ───────────────────────────────────────────────────
setopt auto_cd interactive_comments no_beep
(( ${+commands[dircolors]} )) && eval "$(dircolors -b)"
autoload -Uz compinit && compinit -i
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'
zstyle ':completion:*' list-colors ${(s.:.)LS_COLORS}

# ── Alias ────────────────────────────────────────────────────────────────────
if [[ $OSTYPE == darwin* ]]; then alias ls='ls -G'; else alias ls='ls --color=auto'; fi
alias ll='ls -lh'
alias la='ls -lAh'
alias grep='grep --color=auto'
alias ..='cd ..'
alias ...='cd ../..'
alias gs='git status -sb'
alias gd='git diff'
alias gl='git log --oneline --graph -20'

# ── fzf: Ctrl-R cronologia, Ctrl-T file ──────────────────────────────────────
if (( ${+commands[fzf]} )); then
  # "fzf --zsh" c'è dalla 0.48; le versioni Debian e Ubuntu più vecchie hanno i file a parte.
  if fzf --zsh >/dev/null 2>&1; then
    source <(fzf --zsh)
  elif [[ -r /usr/share/doc/fzf/examples/key-bindings.zsh ]]; then
    source /usr/share/doc/fzf/examples/key-bindings.zsh
  fi
fi

# ── Prompt: powerlevel10k, tema Catppuccin Mocha ─────────────────────────────
# Stile "pure": solo simboli comuni, nessun font da installare. Un ~/.p10k.zsh personale ha la precedenza.
typeset -g POWERLEVEL9K_DISABLE_CONFIGURATION_WIZARD=true
if [[ -r $DEVTOOL_ZSH/plugin/romkatv-powerlevel10k/powerlevel10k.zsh-theme ]]; then
  source "$DEVTOOL_ZSH/plugin/romkatv-powerlevel10k/powerlevel10k.zsh-theme"
  if [[ -r ~/.p10k.zsh ]]; then
    source ~/.p10k.zsh
  else
    source "$DEVTOOL_ZSH/plugin/tolkonepiu-catppuccin-powerlevel10k-themes/themes/.p10k-pure-catppuccin-mocha.zsh"
  fi
  typeset -g POWERLEVEL9K_VCS_HIDE_TAGS=true
  # Se gitstatusd non parte, powerlevel10k userebbe git tramite vcs_info, e git esegue il programma scritto in
  # core.fsmonitor: basterebbe entrare in un progetto ostile. Meglio un prompt senza stato git.
  vcs_info() { vcs_info_msg_0_=; }
fi

# ── Suggerimenti e colori mentre si scrive ───────────────────────────────────
# syntax-highlighting va per ultimo: deve vedere tutti i tasti già definiti.
[[ -r $DEVTOOL_ZSH/plugin/zsh-users-zsh-autosuggestions/zsh-autosuggestions.zsh ]] &&
  source "$DEVTOOL_ZSH/plugin/zsh-users-zsh-autosuggestions/zsh-autosuggestions.zsh"
[[ -r $DEVTOOL_ZSH/plugin/zsh-users-zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ]] &&
  source "$DEVTOOL_ZSH/plugin/zsh-users-zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
true
