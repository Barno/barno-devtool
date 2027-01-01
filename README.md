# barno-devtool

tmux, vim e zsh configurati allo stesso modo in ogni devcontainer, con lo stato degli agenti Claude Code nella barra di tmux.

- **tmux**: barra e colori Catppuccin, mouse, copia negli appunti del computer (OSC 52). Prefisso `Ctrl+b`.
- **vim**: tema Catppuccin, barra, segni git, commenti con `gc`, copia negli appunti.
- **zsh**: prompt powerlevel10k con tema Catppuccin, suggerimenti dalla cronologia, colori mentre si scrive, `Ctrl+R` con fzf.
  Serve un [Nerd Font](https://www.nerdfonts.com) nel terminale.
- **Semafori**: accanto a ogni agente, rosso se aspetta te, arancione se lavora, verde se è fermo.

Pensato per immagini Debian e Ubuntu recenti, arm64 e x86_64.

## Uso

Copiare `src/barno-devtool` dentro la cartella `.devcontainer/` del progetto, poi in `devcontainer.json`:

```json
"features": {
  "./barno-devtool": {}
}
```

Opzioni, tutte accese: `semafori` e `zsh`. Per spegnerne una: `"./barno-devtool": { "zsh": false }`.

Le impostazioni personali in `~/.tmux.conf`, `~/.vimrc` e `~/.zshrc` vengono lette dopo e hanno la precedenza.
