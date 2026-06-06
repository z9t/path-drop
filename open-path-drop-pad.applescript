use framework "AppKit"
use framework "Foundation"

on run {input, parameters}
	set homePath to (current application's NSHomeDirectory()) as text
	set appPath to homePath & "/Applications/PathDropPad.app"
	set appURL to current application's NSURL's fileURLWithPath:appPath
	(current application's NSWorkspace's sharedWorkspace()'s openApplicationAtURL:appURL configuration:(current application's NSWorkspaceOpenConfiguration's configuration()) completionHandler:(missing value))
	return input
end run
