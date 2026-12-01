# Shared environment first: plugins probe PATH at load time.
__dotfiles=${${(%):-%x}:A:h}
source "$__dotfiles/shell/common.sh"

# Framework and plugins
export ZSH="$HOME/.oh-my-zsh"
ZSH_THEME="powerlevel10k/powerlevel10k"
plugins=(git gitfast dirhistory tmux python pip zsh-autosuggestions zsh-syntax-highlighting fzf)
if [[ -r "$HOME/.local/share/nvim/lazy/fzf" ]]; then
    export FZF_BASE="$HOME/.local/share/nvim/lazy/fzf"
fi

source "$ZSH/oh-my-zsh.sh"
[[ -f "$HOME/.p10k.zsh" ]] && source "$HOME/.p10k.zsh"

# User overrides and SSH agent
unsetopt PROMPT_SP  # Don't preserve output missing a final newline.
setopt ignoreeof    # Prevent accidental Ctrl-D exit at an empty prompt.
source "$__dotfiles/shell/autosuggest-ctrl-e.zsh"
source "$__dotfiles/shell/aliases.sh"
source "$__dotfiles/scripts/ssh-reconnect.sh"
unset __dotfiles
