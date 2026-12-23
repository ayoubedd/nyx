# Cache a tool's shell-init output instead of running the tool on every start.
#   _init_cache <tool> <args...> [-- <extra files it depends on>]
# Sets REPLY to the cached file; source it at the call site (not in here, so
# the script's top-level variables don't become locals of this function).
# The file name holds the nix store hash of the binary and of each extra file
# (e.g. a Home Manager config), so an update or config change regenerates it.
function _init_cache() {
  local tool=$1; shift
  local -i sep=${@[(i)--]}
  local -a args=( "${@[1,sep-1]}" ) deps=( "${@[sep+1,-1]}" )
  local bin=${commands[$tool]:A} dep
  REPLY=
  [[ -n $bin ]] || return 1

  local key=${${bin#/nix/store/}%%-*}
  for dep in $deps; do
    dep=${dep:A}
    [[ $dep == /nix/store/* ]] && key+=-${${dep#/nix/store/}%%-*}
  done

  local dir=${XDG_CACHE_HOME:-$HOME/.cache}/zsh/init
  local file=$dir/$tool-$key.zsh
  if [[ ! -s $file ]]; then
    mkdir -p $dir
    rm -f $dir/$tool-*(N)    # stale versions (and their .zwc)
    "$bin" "${args[@]}" >| $file.$$ && mv -f $file.$$ $file || {
      rm -f $file.$$
      return 1
    }
  fi
  REPLY=$file
}

# zoxide
_init_cache zoxide init zsh && source $REPLY

# direnv
_init_cache direnv hook zsh && source $REPLY

# atuin: resolved here, sourced in zvm_after_init. The hook runs inside zvm's
# zvm_exec_commands, whose `local commands` hides zsh's $commands table, so
# _init_cache can't look the binary up from there.
_init_cache atuin init zsh -- ${XDG_CONFIG_HOME:-$HOME/.config}/atuin/config.toml &&
  typeset -g _atuin_init=$REPLY

# zsh-vi-mode resets the keymaps when it initialises (on the first prompt,
# after all of conf.d has run), which wiped atuin's ^R and could drop other
# insert-mode bindings. Anything that binds keys goes in this hook instead.
function zvm_after_init() {
  [[ -n $_atuin_init ]] && source $_atuin_init

  bindkey '^x' insert-sudo
  bindkey -M viins '^ ' autosuggest-accept
}
