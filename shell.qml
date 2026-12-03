import Quickshell
import Quickshell.Io

// Entry point for this config.
//
// Run it with:            qs -c diva-launcher
// Toggle it from anywhere: qs -c diva-launcher ipc call launcher toggle
//
// See README.md for how to wire that up to a Hyprland keybind.

ShellRoot {
    Launcher {
        id: launcher
    }

    IpcHandler {
        target: "launcher"

        function toggle(): void { launcher.toggle(); }
        function open(): void { launcher.show(); }
        function close(): void { launcher.hide(); }
    }
}
