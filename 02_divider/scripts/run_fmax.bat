@echo off
call settings64.bat
cd /d "%~dp0"
call vivado -mode batch -source fmax_ooc.tcl -nojournal -log vivado.log
pause