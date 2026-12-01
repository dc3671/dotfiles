# Remove once the installed plugin includes zsh-users/zsh-autosuggestions#865.
(( $+widgets[autosuggest-fetch] )) || return 0

_dotfiles_ctrl_e() {
    if [[ -z $RBUFFER && -n $POSTDISPLAY ]]; then
        # Queued keys can leave the suffix stale. Refresh synchronously for this keypress only.
        local ZSH_AUTOSUGGEST_USE_ASYNC
        unset ZSH_AUTOSUGGEST_USE_ASYNC
        zle autosuggest-fetch
    fi
    zle end-of-line
}
zle -N _dotfiles_ctrl_e
bindkey -M emacs '^E' _dotfiles_ctrl_e
