@echo off
rem ============================================================
rem  Click by Chris Tools - lancement normal
rem  L'outil demande les droits administrateur (fenetre UAC).
rem ============================================================
cd /d "%~dp0"
if not exist "%~dp0ClickByChris.ps1" (
    echo Fichier ClickByChris.ps1 introuvable a cote de ce lanceur.
    echo Decompressez tout le dossier avant de lancer l'outil.
    pause
    exit /b 1
)
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "%~dp0ClickByChris.ps1"
