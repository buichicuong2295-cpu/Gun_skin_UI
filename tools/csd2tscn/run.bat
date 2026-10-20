@echo off
if defined HOME (echo %HOME%) else (set HOME=%cd%)

set input_folder=%HOME%/../tools/ccs/cocosstudio/game
set output_folder=%HOME%/../godot_bingo
set res_root=%HOME%/../res
set ccs_res=%HOME%/../tools/ccs/cocosstudio

echo === Step 1: Convert spritesheets (plist -> atlas PNG + .tres) ===
python plist2tres.py --plist-dir %res_root%/art/spriteSheet --plist-dir %res_root%/localize/art/spriteSheet -o %output_folder% --source-root %res_root%

echo.
echo === Step 2: Convert CSD -> TSCN + copy referenced resources ===
python csd2tscn.py %input_folder% -o %output_folder% --recursive --window-width 640 --window-height 1136 --resource-root %ccs_res% --plist-dir %res_root%/art/spriteSheet --plist-dir %res_root%/localize/art/spriteSheet --ignore-folder-name in
