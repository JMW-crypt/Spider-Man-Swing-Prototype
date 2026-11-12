@echo off
rem Converts every FBX in raw_mixamo\ and custom_fbx\ into godot_ready\*.glb + manifest.json.
rem Optional: convert_animations.bat --only=ninja_run
cd /d "%~dp0..\.."
"..\GodotEngine\Godot_v4.7.2-stable_win64.exe" --headless --path . -s tools/animation_pipeline/convert_spiderman_animations.gd -- %*
