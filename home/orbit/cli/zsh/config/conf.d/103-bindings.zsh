zmodload zsh/complist

# edit command in editor
autoload -z edit-command-line
zle -N edit-command-line
bindkey -M vicmd 'e' edit-command-line

bindkey -M menuselect 'h' vi-backward-char
bindkey -M menuselect 'k' vi-up-line-or-history
bindkey -M menuselect 'l' vi-forward-char
bindkey -M menuselect 'j' vi-down-line-or-history

# Insert sudo before command
function insert_sudo() {
  zle beginning-of-line;
  zle -U 'sudo '
}
zle -N insert-sudo insert_sudo
# ^x and ^space (autosuggest-accept) are bound in zvm_after_init (900-startup)

bindkey -M menuselect '?' history-incremental-search-forward
bindkey -M menuselect '/' history-incremental-search-backward

bindkey -M vicmd yy zsh-system-clipboard-vicmd-vi-yank-whole-line
bindkey -M viopp y zsh-system-clipboard-vicmd-vi-yank

# Open yazi from normal mode; cd to where it was left.
function yazi_shim() {
	local tmp="$(mktemp -t "yazi-cwd.XXXXXX")" cwd
	zle -I
	# A widget's stdin isn't the terminal: give yazi the tty explicitly.
	yazi --cwd-file="$tmp" </dev/tty
	if cwd="$(<"$tmp")" && [[ -n $cwd && $cwd != $PWD ]]; then
		builtin cd -- "$cwd"
	fi
	rm -f -- "$tmp"
	# Rerun the precmd hooks (prompt's dir/git info, direnv) and redraw.
	local hook
	for hook in $precmd_functions; do "$hook"; done
	zle reset-prompt
}

zle -N yazi_shim
bindkey -M vicmd f yazi_shim
