import Foundation
import SimpleTileCore

// Entry point. Scaffold dispatch only — real subcommand handling (apply/validate)
// and the menubar/hotkey/tap/HUD app are added by the cli-assistant plan tasks.
let args = Array(CommandLine.arguments.dropFirst())

switch args.first {
case "version", "--version":
    print("mac-simple-tile \(SimpleTileCore.version)")
case "apply", "validate":
    FileHandle.standardError.write(Data("not yet implemented\n".utf8))
    exit(1)
default:
    // No args → would launch the menubar app. Scaffold prints and exits.
    print("mac-simple-tile \(SimpleTileCore.version) (scaffold)")
}
