import Quickshell.Hyprland

// A Hyprland global shortcut for this shell. Bound in hypr/binds.lua with
// nyx("<name>") (hl.dsp.global("nyx:<name>")); handled in-process, so a key
// press doesn't spawn anything. List them with `hyprctl globalshortcuts`.
GlobalShortcut {
    appid: "nyx"
}
