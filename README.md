# barno-devtool

tmux, vim e zsh configurati allo stesso modo in ogni devcontainer, con lo stato degli agenti Claude Code nella barra di tmux.

- **tmux**: barra e colori Catppuccin, mouse, copia negli appunti del computer (OSC 52). Prefisso `Ctrl+b`.
- **vim**: tema Catppuccin, barra, segni git, commenti con `gc`, copia negli appunti.
- **zsh**: prompt powerlevel10k con tema Catppuccin, suggerimenti dalla cronologia, colori mentre si scrive, `Ctrl+R` con fzf. Nessun font da installare.
- **Semafori**: accanto a ogni agente, rosso se aspetta te, arancione se lavora, verde se è fermo.
- **Barra di Claude**: modello, effort, contesto usato e ramo git. Vince su quella in `~/.claude/settings.json`.

Claude Code parte nella modalità classica (`CLAUDE_CODE_DISABLE_ALTERNATE_SCREEN=1`): quella a schermo intero cattura il mouse, e selezione e copia di tmux non funzionerebbero.

Pensato per immagini Debian e Ubuntu recenti, arm64 e x86_64.

## Uso

Copiare `src/barno-devtool` dentro la cartella `.devcontainer/` del progetto, poi in `devcontainer.json`:

```json
"features": {
  "./barno-devtool": {}
}
```

Opzioni, tutte accese: `semafori`, `barra` e `zsh`. Per spegnerne una: `"./barno-devtool": { "zsh": false }`.

Le impostazioni personali in `~/.tmux.conf`, `~/.vimrc` e `~/.zshrc` vengono lette dopo e hanno la precedenza.

`install.sh` è fatto per i container: gira da root e scrive in `/etc`. Non lanciarlo direttamente sul proprio computer.

## Provarlo senza un progetto

Da questa cartella, in un container usa e getta:

```bash
docker run --rm -it \
  -e BARNO_DEVTOOL=container -e SHELL=/bin/zsh -e COLORTERM=truecolor \
  -v "$PWD/src/barno-devtool:/pacchetto:ro" \
  debian:trixie-slim \
  bash -c 'bash /pacchetto/install.sh && touch ~/.zshrc && cd && git init -q prova && cd prova && exec zsh'
```

## Se qualcosa non va

| Sintomo | Causa probabile |
|---|---|
| Colori sbiaditi | Il terminale non supporta i colori a 24 bit |
| " Copiato " non compare dentro `claude` | Claude Code è a schermo intero: manca `CLAUDE_CODE_DISABLE_ALTERNATE_SCREEN=1` |
| `\r: command not found` | File con fine riga di Windows: clonare da dentro WSL |
| Pallini assenti | `claude` avviato fuori da tmux |
