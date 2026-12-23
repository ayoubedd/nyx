# Timezsh start
if [ -n "${ZSH_DEBUGRC+1}" ]; then zmodload zsh/zprof; fi

# Ensuring Zap installed
[ ! -f "${XDG_DATA_HOME:-$HOME/.local/share}/zap/zap.zsh" ] &&
  zsh <(curl -s https://raw.githubusercontent.com/zap-zsh/zap/master/install.zsh) --branch release-v1

source "${XDG_DATA_HOME:-$HOME/.local/share}/zap/zap.zsh"

# Loading config files
for FILE in "$ZDOTDIR/conf.d"/[0-9]*.zsh(Nn); do
  source "$FILE"
done

plug "reobin/typewritten"
plug "zsh-users/zsh-autosuggestions"
plug "zsh-users/zsh-completions"
plug "jeffreytse/zsh-vi-mode"
plug "TunaCuma/zsh-vi-man"
plug "wazum/zsh-directory-dot-expansion"
plug "hlissner/zsh-autopair"
plug "kutsan/zsh-system-clipboard"
# After every plugin that defines ZLE widgets, per its docs.
plug "zsh-users/zsh-syntax-highlighting"
# After syntax-highlighting: that saves and restores all aliases with
# `alias -L` while loading, which can't print calc's `=` alias and drops it.
# calc defines no widgets, so it's fine here.
plug "arzzen/calc.plugin.zsh"

# Foreground Completion Initialization
autoload -Uz compinit
() {
  local cache=${XDG_CACHE_HOME:-$HOME/.cache}/zsh
  # One dump per NixOS generation: a rebuild changes the store path, so new
  # completions are picked up by the next shell, without a timer. After a
  # `zap update` that adds completions: rm ~/.cache/zsh/zcompdump*
  typeset -g ZSH_COMPDUMP=$cache/zcompdump-${${:-/nix/var/nix/profiles/system}:A:t}
  if [[ -s $ZSH_COMPDUMP ]]; then
    compinit -C -d $ZSH_COMPDUMP
  else
    mkdir -p $cache
    rm -f $cache/zcompdump*(N)    # old generations' dumps (and their .zwc)
    compinit -i -d $ZSH_COMPDUMP
  fi
}

# `zoxide init` (900-startup) registers z's completion only if compdef already
# exists, and compinit runs after conf.d: register it here.
(( $+functions[__zoxide_z_complete] )) && compdef __zoxide_z_complete z

# Background Auto-Compilation (Silent, Non-blocking)
() {
  # Completely sever connection to the terminal tty
  exec 1>/dev/null 2>&1
  
  autoload -Uz zrecompile
  local -a configs
  
  # The dotfiles and conf.d/* are NOT compiled: Home Manager links them to
  # the nix store, where every file is dated 1970. A .zwc would then always
  # look newer than its source, so zsh would keep loading the stale compiled
  # copy after an edit and zrecompile would never rebuild it.

  # 0. The completion dump (loads ~2x faster compiled)
  configs=( "$ZSH_COMPDUMP"(N.) )
  # Cached tool init scripts (conf.d/900-startup.zsh)
  configs+=( "${XDG_CACHE_HOME:-$HOME/.cache}"/zsh/init/*.zsh(N.) )

  # 1. Zap's core engine files
  configs+=( "$ZAP_DIR"/zap.zsh(N) )
  configs+=( "$ZAP_DIR"/functions/*(N.) )

  # 2. Lean Plugin Entry Files Only
  # This looks exactly inside each plugin folder for files matching the folder name
  local plugin_dir
  for plugin_dir in "$ZAP_DIR"/plugins/*(N/); do
    local name="${plugin_dir:t}" # Gets just the folder name (e.g., "zsh-autosuggestions")
    
    # Target only the specific entry file entry points
    configs+=( "$plugin_dir/$name.plugin.zsh"(N.) )
    configs+=( "$plugin_dir/$name.zsh"(N.) )
    configs+=( "$plugin_dir/$name.sh"(N.) )
    
    # Special fallback case: some plugins just use "plugin.zsh" or a generic name
    if [[ ! -f "$plugin_dir/$name.plugin.zsh" && ! -f "$plugin_dir/$name.zsh" ]]; then
      configs+=( "$plugin_dir"/*.plugin.zsh(N.) )
    fi
  done

  # 3. Run compile on the refined list
  local config
  for config in $configs; do
    zrecompile -p -q "$config"
  done
} >/dev/null 2>&1 &|

# Timezsh end
if [ -n "${ZSH_DEBUGRC+1}" ]; then zprof; fi
