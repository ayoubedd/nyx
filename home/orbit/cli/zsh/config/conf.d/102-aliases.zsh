# ls
local ls=exa
alias exa="$ls --icons always"
alias {l,ls}="$ls"
alias lsa="$ls -lah"
alias ll="$ls -lh"

# Stack
alias -- -='cd -'
alias d='dirs -v'
for index ({1..9}) alias "$index"="cd +${index}"; unset index

# to check if vpn works
alias myip="curl -fsS https://icanhazip.com"

# Sanity flags
alias cp="cp -ri"
alias rm="rm -i"
alias df='df -h'
alias makej="make -j \`nproc\`"
alias cat="bat --plain"
alias grep="grep --color=auto"
alias mkdir="mkdir -p"

# orbit is not in the docker group (hosts/x1/users.nix): the rootful daemon
# is reached through sudo, which asks for the YubiKey, a finger or the password.
alias docker="sudo docker"

alias o="xdg-open"
alias path='echo -e ${PATH//:/\\n}'
alias pg="ping 1.0.0.1 -c 5"
# Fingerprint reader stuck (no polkit password: hosts/x1/security.nix)
alias fpfix="systemctl stop fprintd"
alias vi=nvim
alias e="$EDITOR"

alias timezsh="time ZSH_DEBUGRC=1 zsh -i -c exit"
