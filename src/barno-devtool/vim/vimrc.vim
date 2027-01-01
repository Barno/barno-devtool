" Nel container install.sh lo copia in /etc/vim/vimrc.local. Il ~/.vimrc dell'utente viene letto dopo e può cambiare tutto.

" Senza ~/.vimrc, Vim carica defaults.vim per ultimo e annullerebbe queste impostazioni: lo si carica ora.
" Il vimrc di sistema del Mac può impostare skip_defaults_vim, che lo farebbe saltare: niente sintassi.
unlet! g:skip_defaults_vim
source $VIMRUNTIME/defaults.vim
let g:skip_defaults_vim = 1

" ── Aspetto ─────────────────────────────────────────────────────────────────
set number signcolumn=yes cursorline
set background=dark
set laststatus=2 wildmenu
" Stesse funzioni, colori diversi: si vede subito se vim gira nel container (più scuro) o sull'host.
" BARNO_DEVTOOL=container la imposta devcontainer-feature.json.
let s:tema = $BARNO_DEVTOOL ==# 'container' ? 'catppuccin_mocha' : 'catppuccin_frappe'
set splitright splitbelow
" Un plugin mancante non deve dare errori: si controlla prima che ci sia.
if !empty(globpath(&packpath, 'pack/*/start/*/plugin/lightline.vim'))
  set noshowmode
  if !empty(globpath(&packpath, 'pack/*/start/*/autoload/lightline/colorscheme/' . s:tema . '.vim'))
    let g:lightline = {'colorscheme': s:tema}
  endif
endif

" ── Terminale ───────────────────────────────────────────────────────────────
" Vim riconosce da solo xterm, non tmux: colori veri, mouse e incolla vanno dichiarati.
if &term =~# '^\%(tmux\|screen\)'
  let &t_8f = "\<Esc>[38;2;%lu;%lu;%lum"
  let &t_8b = "\<Esc>[48;2;%lu;%lu;%lum"
  let &t_BE = "\<Esc>[?2004h"
  let &t_BD = "\<Esc>[?2004l"
  let &t_PS = "\<Esc>[200~"
  let &t_PE = "\<Esc>[201~"
  set ttymouse=sgr
endif
set mouse=a
" Fuori da tmux il terminale potrebbe non avere i colori veri: il tema ripiega sui 256.
if !empty($TMUX) || $COLORTERM =~# '^\%(truecolor\|24bit\)$'
  set termguicolors
endif
try
  execute 'colorscheme' s:tema
catch /^Vim\%((\a\+)\)\=:E185/
endtry

" ── Ricerca ─────────────────────────────────────────────────────────────────
set hlsearch ignorecase smartcase
" Ctrl-L toglie anche l'evidenziazione.
nnoremap <silent> <C-L> :nohlsearch<CR><C-L>

" ── Indentazione ────────────────────────────────────────────────────────────
set autoindent expandtab tabstop=4 shiftwidth=4 softtabstop=4
augroup devtool_indent
  autocmd!
  autocmd FileType javascript,typescript,javascriptreact,typescriptreact,json,yaml,html,css,scss,vue setlocal shiftwidth=2 softtabstop=2
  " Un file già indentato con i tab resta con i tab.
  autocmd BufReadPost * if search('^\t', 'nw') && !search('^  ', 'nw') | setlocal noexpandtab shiftwidth=0 softtabstop=0 | endif
augroup END

" ── Annulla ─────────────────────────────────────────────────────────────────
" Resta anche dopo aver chiuso il file, finché vive il container (sull'host, sempre). Mai accanto ai file del progetto.
set undofile undodir=~/.local/state/vim/undo
silent! call mkdir(expand(&undodir), 'p', 0700)

" ── Sicurezza ───────────────────────────────────────────────────────────────
" Aprire un file non deve eseguire nulla di ciò che sta nel progetto: niente impostazioni scritte nei file,
" e gitgutter non avvia il programma indicato da core.fsmonitor.
set nomodeline noexrc
let g:gitgutter_git_args = '-c core.fsmonitor=false'

" ── Plugin ──────────────────────────────────────────────────────────────────
" Stanno in /usr/share/vim/vimfiles/pack, installati da install.sh. gc commenta: vim-commentary, perché il pacchetto
" "comment" incluso in Vim manca nelle versioni meno recenti, come quella di Ubuntu 24.04.
" Segni delle modifiche git aggiornati dopo 300 ms, non 4 secondi.
set updatetime=300

" ── Copia ───────────────────────────────────────────────────────────────────
" Ogni yank arriva negli appunti: con pbcopy se vim gira sul Mac, altrimenti con OSC 52 (tramite tmux o diretto).
function! s:Copia() abort
  " Solo yank, e solo dell'utente: surround ne fa di interni, da dentro una funzione.
  if v:event.operator !=# 'y' || expand('<stack>') =~# '^function '
    return
  endif
  let l:testo = copy(v:event.regcontents)
  if v:event.regtype ==# 'V'
    call add(l:testo, '')
  endif
  if executable('pbcopy')
    call system('pbcopy', l:testo)
    let s:esito = v:shell_error
  elseif !empty($TMUX)
    call system('tmux load-buffer -w -', l:testo)
    let s:esito = v:shell_error
  else
    let s:esito = 0
    call echoraw("\<Esc>]52;c;" . trim(system('base64 -w0', l:testo)) . "\x07")
  endif
endfunction
function! s:Avviso() abort
  if s:esito == 0 | echo 'Copiato' | else | echohl ErrorMsg | echo 'Copia non riuscita' | echohl None | endif
endfunction
let s:esito = 0
augroup devtool_copia
  autocmd!
  autocmd TextYankPost * call s:Copia()
augroup END
" Con mouse=a la selezione è di vim, non del terminale: al rilascio del tasto si copia e si esce da VISUAL.
" 2- e 3- sono il doppio e il triplo clic (parola, riga).
for s:clic in ['', '2-', '3-']
  execute 'xnoremap <silent> <' . s:clic . 'LeftRelease> <' . s:clic . 'LeftRelease>y<Cmd>call <SID>Avviso()<CR>'
endfor
