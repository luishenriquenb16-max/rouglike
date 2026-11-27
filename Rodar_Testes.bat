@echo off
title Aether Crypt — Suite de Testes Automatizados
set "GODOT=C:\Users\Luis\Desktop\Godot_v4.7.2-stable_win64.exe"
echo === 1. Auditoria de Assets 2D ===
python "%~dp0tools\audit_assets.py"
echo.
echo === 2. Testes Unitarios e Integracao (Godot Headless) ===
"%GODOT%" --headless --path "%~dp0." "res://tests/run_tests.tscn"
pause
