@echo off
rem MacLook - instalador (duplo clique). Aceita os mesmos parametros do instalar.ps1, ex.: instalar.bat -WhatIf
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0instalar.ps1" %*
set ERR=%ERRORLEVEL%
if "%MACLOOK_SEM_PAUSA%"=="" pause
exit /b %ERR%
