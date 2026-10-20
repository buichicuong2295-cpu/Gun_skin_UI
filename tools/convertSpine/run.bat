@echo off
if defined HOME (echo %HOME%) else (set HOME=%cd%)

set input_folder=%HOME%/input
set output_folder=%HOME%/output

python spine_convert_3to4.py --batch %input_folder% --output-dir %output_folder%