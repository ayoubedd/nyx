mod = "SUPER"
terminal = "kitty"
terminal_floating = "kitty --class floating-terminal"
file_manager = "thunar"
browser = "librewolf"

left = "h"
right = "l"
up = "k"
down = "j"
snaparea =
	"grim -g \"$(slurp)\" - | tee ~/Pictures/Screenshots/$(date +%Y%m%d_%Hh%Mm%Ss)_area.png | wl-copy -t 'image/png'"

-- Long-lived apps (terminal, browser, file manager): started through uwsm so
-- each gets its own systemd scope and the session environment.
function launch(cmd)
	return hl.dsp.exec_cmd("uwsm app -- " .. cmd)
end

-- One-shot commands (volume, brightness, lock, color picker): run directly.
-- `uwsm app` starts a Python process first, which adds latency to every
-- press (and to every repeat of a held volume/brightness key).
function exec_cmd(cmd)
	return hl.dsp.exec_cmd(cmd)
end

-- Trigger a quickshell GlobalShortcut (appid "nyx"). Handled inside the
-- running shell, so nothing is spawned per key press (unlike
-- `qs -c nyx ipc call ...`, which starts a whole qs process every time).
-- Does nothing if quickshell isn't running.
function nyx(name)
	return hl.dsp.global("nyx:" .. name)
end
