@echo off
title Aether Crypt — Action Roguelike LAN
set "GODOT=C:\Users\Luis\Desktop\Godot_v4.7.2-stable_win64.exe"
if exist "%~dp0build\AetherCrypt.exe" (
    start "" "%~dp0build\AetherCrypt.exe"
    exit /b 0
)
if exist "%~dp0build\AetherCrypt.pck" (
    start "" "%GODOT%" --main-pack "%~dp0build\AetherCrypt.pck"
    exit /b 0
)
start "" "%GODOT%" --path "%~dp0."
