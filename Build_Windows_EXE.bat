@echo off
title Aether Crypt — Exportar Executavel Windows (.exe)
set "GODOT=C:\Users\Luis\Desktop\Godot_v4.7.2-stable_win64.exe"
set "TPL_DIR=%APPDATA%\Godot\export_templates\4.7.2.stable"

if not exist "%TPL_DIR%\windows_release_x86_64.exe" (
    echo [AVISO] Export Templates do Godot 4.7.2.stable nao encontrados em:
    echo   %TPL_DIR%
    echo.
    echo Para gerar o executavel standalone (.exe):
    echo   Opcao A: Abra o Godot 4.7.2 ^> Editor ^> Gerenciar Modelos de Exportacao ^> Baixar e Instalar.
    echo   Opcao B: Baixe Godot_v4.7.2-stable_export_templates.tpz e extraia em %TPL_DIR%
    echo.
    echo Enquanto isso, exportando pacote jogavel build\AetherCrypt.pck...
    if not exist "%~dp0build" mkdir "%~dp0build"
    "%GODOT%" --headless --path "%~dp0." --export-pack "Windows Desktop" "%~dp0build\AetherCrypt.pck"
    pause
    exit /b 0
)

if not exist "%~dp0build" mkdir "%~dp0build"
echo Exportando build\AetherCrypt.exe (Windows 64-bit)...
"%GODOT%" --headless --path "%~dp0." --export-release "Windows Desktop" "%~dp0build\AetherCrypt.exe"
echo.
if exist "%~dp0build\AetherCrypt.exe" (
    echo [OK] Executavel gerado com sucesso em: %~dp0build\AetherCrypt.exe
) else (
    echo [ERRO] Falha ao gerar executavel. Verifique o console acima.
)
pause
