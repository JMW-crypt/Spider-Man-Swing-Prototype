@echo off
rem Builds the non-debug (release) game into C:\Users\jwidh\Games\WebSwing\.
rem Run this again after any change to the game to refresh the build.
rem Needs the Godot 4.7.2 export templates (already installed in
rem %APPDATA%\Godot\export_templates\4.7.2.stable).
cd /d "%~dp0"
set GODOT=GodotEngine\Godot_v4.7.2-stable_win64.exe
set OUT=C:\Users\jwidh\Games\WebSwing
if not exist "%OUT%" mkdir "%OUT%"
echo Importing...
"%GODOT%" --headless --path WebSwingAuto --import > nul 2>&1
echo Exporting release build...
"%GODOT%" --headless --path WebSwingAuto --export-release "Windows Desktop" "%OUT%\WebSwing.exe"
if exist "%OUT%\WebSwing.exe" (
  echo Done: %OUT%\WebSwing.exe
) else (
  echo Export failed - see the messages above.
)
