use framework "AppKit"
use framework "Foundation"
use scripting additions


property dialogButtonResult : 1001
property dialogFileName : ""
property dialogFileContent : ""
property dialogFolderPath : ""


on run
	-- Determine the folder represented by Finder's active tab.
	try
		tell application "Finder"
			set destinationFolder to insertion location as alias
		end tell
		
		set folderPath to POSIX path of destinationFolder
	on error errorMessage number errorNumber
		display alert "Cannot determine the destination folder" message ¬
			"Open a normal folder in Finder and try again." & return & return & ¬
			"Error " & errorNumber & ": " & errorMessage
		return
	end try
	
	if folderPath does not end with "/" then
		set folderPath to folderPath & "/"
	end if
	
	set my dialogFolderPath to folderPath
	set my dialogButtonResult to 1001
	set my dialogFileName to ""
	set my dialogFileContent to ""
	
	-- Construct and display the interface on AppKit's main thread.
	my performSelectorOnMainThread:"showCreateFileDialog:" ¬
		withObject:(missing value) ¬
		waitUntilDone:true
	
	-- 1000 is the Create button.
	if my dialogButtonResult is not 1000 then
		return
	end if
	
	set fileName to my dialogFileName
	set fileContent to my dialogFileContent
	
	-- Trim whitespace around the filename.
	set whitespaceSet to current application's NSCharacterSet's ¬
		whitespaceAndNewlineCharacterSet()
	
	set fileNameObject to current application's NSString's ¬
		stringWithString:fileName
	
	set fileNameObject to fileNameObject's ¬
		stringByTrimmingCharactersInSet:whitespaceSet
	
	set fileName to fileNameObject as text
	
	-- Validate the filename.
	if fileName is "" then
		display alert "No filename entered" message ¬
			"Please enter a filename."
		return
	end if
	
	if fileName is "." or fileName is ".." then
		display alert "Invalid filename" message ¬
			"Please enter a normal filename."
		return
	end if
	
	if fileName contains "/" or fileName contains ":" then
		display alert "Invalid filename" message ¬
			"The filename cannot contain a slash or colon."
		return
	end if
	
	set filePath to folderPath & fileName
	
	-- Check for an existing file, directory, or symbolic link.
	try
		set existenceCommand to ¬
			"if [ -e " & quoted form of filePath & ¬
			" ] || [ -L " & quoted form of filePath & ¬
			" ]; then printf 'exists'; else printf 'missing'; fi"
		
		set existenceResult to do shell script existenceCommand
	on error errorMessage number errorNumber
		display alert "Could not check the filename" message ¬
			"Error " & errorNumber & ": " & errorMessage
		return
	end try
	
	if existenceResult is "exists" then
		display alert "That name already exists" message ¬
			"A file or folder named \"" & fileName & ¬
			"\" already exists in:" & return & folderPath
		return
	end if
	
	-- Create the file and write the optional UTF-8 content.
	-- Blank content creates a zero-byte file.
	-- set -C prevents accidental overwriting.
	try
		set creationCommand to ¬
			"set -C; /usr/bin/printf %s " & quoted form of fileContent & ¬
			" > " & quoted form of filePath
		
		do shell script creationCommand
	on error errorMessage number errorNumber
		display alert "The file could not be created" message ¬
			"Destination:" & return & filePath & return & return & ¬
			"Error " & errorNumber & ": " & errorMessage
		return
	end try
	
	-- Resolve the newly created file.
	try
		set newFileAlias to POSIX file filePath as alias
	on error errorMessage number errorNumber
		display alert "The file was created, but could not be located" message ¬
			"Path:" & return & filePath & return & return & ¬
			"Error " & errorNumber & ": " & errorMessage
		return
	end try
	
	-- Reveal and select the file in Finder.
	try
		tell application "Finder"
			reveal newFileAlias
			activate
		end tell
	on error errorMessage number errorNumber
		display alert "The file was created, but Finder could not reveal it" message ¬
			"Path:" & return & filePath & return & return & ¬
			"Error " & errorNumber & ": " & errorMessage
	end try
end run


-- This handler runs synchronously on AppKit's main thread.
on showCreateFileDialog:ignoredValue
	if not ((current application's NSThread's isMainThread()) as boolean) then
		set my dialogButtonResult to 1001
		return
	end if
	
	-- Bring the application to the foreground.
	set runningApplication to current application's ¬
		NSRunningApplication's currentApplication()
	
	runningApplication's activateWithOptions:1
	
	-- Main container.
	set dialogView to current application's NSView's alloc()'s ¬
		initWithFrame:{{0, 0}, {520, 280}}
	
	-- Filename label.
	set filenameLabel to current application's NSTextField's ¬
		labelWithString:"Filename:"
	
	filenameLabel's setFrame:{{0, 255}, {520, 20}}
	dialogView's addSubview:filenameLabel
	
	-- Filename field.
	set filenameField to current application's NSTextField's alloc()'s ¬
		initWithFrame:{{0, 222}, {520, 26}}
	
	filenameField's setStringValue:"untitled.txt"
	filenameField's setPlaceholderString:"example.txt"
	dialogView's addSubview:filenameField
	
	-- Content label.
	set contentLabel to current application's NSTextField's ¬
		labelWithString:"File content (optional):"
	
	contentLabel's setFrame:{{0, 194}, {520, 20}}
	dialogView's addSubview:contentLabel
	
	-- Multiline plain-text editor.
	set contentTextView to current application's NSTextView's alloc()'s ¬
		initWithFrame:{{0, 0}, {500, 180}}
	
	contentTextView's setRichText:false
	contentTextView's setAllowsUndo:true
	contentTextView's setAutomaticQuoteSubstitutionEnabled:false
	contentTextView's setAutomaticDashSubstitutionEnabled:false
	contentTextView's setAutomaticSpellingCorrectionEnabled:false
	contentTextView's setAutomaticTextReplacementEnabled:false
	contentTextView's setFont:(current application's NSFont's ¬
		userFixedPitchFontOfSize:13)
	contentTextView's setString:""
	
	-- Scrollable container for the content editor.
	set contentScrollView to current application's NSScrollView's alloc()'s ¬
		initWithFrame:{{0, 0}, {520, 186}}
	
	contentScrollView's setHasVerticalScroller:true
	contentScrollView's setHasHorizontalScroller:false
	contentScrollView's setBorderType:(current application's NSBezelBorder)
	contentScrollView's setDocumentView:contentTextView
	
	dialogView's addSubview:contentScrollView
	
	-- Build the alert.
	set newFileAlert to current application's NSAlert's alloc()'s init()
	
	newFileAlert's setMessageText:"Create New File"
	newFileAlert's setInformativeText:("Destination:" & return & ¬
		(my dialogFolderPath))
	newFileAlert's addButtonWithTitle:"Create"
	newFileAlert's addButtonWithTitle:"Cancel"
	newFileAlert's setAccessoryView:dialogView
	
	-- Put keyboard focus in the filename field.
	set alertWindow to newFileAlert's |window|()
	alertWindow's setInitialFirstResponder:filenameField
	
	-- Select the default filename.
	filenameField's selectText:(missing value)
	
	-- Show the dialog and remember the result.
	set my dialogButtonResult to (newFileAlert's runModal()) as integer
	
	if my dialogButtonResult is 1000 then
		set my dialogFileName to (filenameField's stringValue()) as text
		set my dialogFileContent to (contentTextView's |string|()) as text
	end if
end showCreateFileDialog:
