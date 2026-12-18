---
description: Start a native desktop app with ChronoUI, e.g. "/chronoui:new Notes" or "/chronoui:new Timer D:\apps\Timer a countdown with presets and a big readout"
argument-hint: <Name> [folder] [what it should do]
---
Use the `chronoui` skill to start a new ChronoUI desktop app from this request: $ARGUMENTS

1. Run `doctor`. If a toolchain is missing, show the user the install command it prints and stop until they say yes.
2. The first word is the app name. If no folder is given, propose `<current directory>/<Name>` and ask before creating it.
3. Run `new <Name> <Folder>`. If the request says what the app should do, write it (read `reference/API.md` and the closest example first); otherwise keep the template's greeting app.
4. Run `build <Folder>` until it is green with 0 warnings, then `shot` the program and Read the PNG; fix the layout until it looks right.
5. Reply with where the project and the program are, and show the screenshot.
