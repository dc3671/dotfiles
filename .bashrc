# Shared environment first: plugins probe PATH at load time.
__dotfiles=$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")
source "$__dotfiles/shell/common.sh"

# Framework and plugins
export OSH="$HOME/.oh-my-bash"
OSH_THEME="pzq"
completions=(git composer pip)
aliases=(general)
plugins=(git bashmarks)
export _ble_contrib_fzf_base="$HOME/.local/share/nvim/lazy/fzf"

[[ -f "$OSH/oh-my-bash.sh" ]] && source "$OSH/oh-my-bash.sh"
[[ -f "$HOME/ble.sh/out/ble.sh" ]] && source "$HOME/ble.sh/out/ble.sh"

# User overrides and SSH agent
source "$__dotfiles/shell/aliases.sh"
# Non-login SSH commands (rsync/scp) also read .bashrc; leave their agent alone.
if [[ $- == *i* ]] || shopt -q login_shell; then
    source "$__dotfiles/scripts/ssh-reconnect.sh"
fi
unset __dotfiles
