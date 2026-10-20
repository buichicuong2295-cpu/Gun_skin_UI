@echo off
if defined HOME (echo %HOME%) else (set HOME=%cd%) 

set input_folder=%HOME%/../tools/ccs/cocosstudio/game
set output_folder=%HOME%/../godot_bingo


python csd2tscn.py %input_folder% -o %output_folder% --recursive --window-width 640 --window-height 1136