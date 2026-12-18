---
description: Build the ChronoUI app in this folder (or the one given) and show a screenshot of its window, e.g. "/chronoui:shot" or "/chronoui:shot D:\apps\Timer --dark"
argument-hint: [project folder] [program arguments]
---
Use the `chronoui` skill: build the ChronoUI project in the folder given in "$ARGUMENTS" (else the current directory) with its `build` command, then take a `shot` of the program it prints (pass any remaining arguments as the program's arguments, `-ExeArgs` on Windows) into `<project>/build/shot.png`, and Read the PNG.

Reply with one or two lines on what the window shows, anything that looks wrong (clipped text, overlaps, contrast), and the PNG's path. Do not change the code unless the user asks.
