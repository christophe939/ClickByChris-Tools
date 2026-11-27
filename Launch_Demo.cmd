@echo off
rem ============================================================
rem  Click by Chris Tools - MODE DEMO
rem  Toutes les actions sont simulees : rien n'est modifie sur
rem  le PC et les droits administrateur ne sont pas demandes.
rem ============================================================
cd /d "%~dp0"
if not exist "%~dp0ClickByChris.ps1" (
    echo Fichier ClickByChris.ps1 introuvable a cote de ce lanceur.
    echo Decompressez tout le dossier avant de lancer l'outil.
    pause
    exit /b 1
)
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "%~dp0ClickByChris.ps1" -Demo
