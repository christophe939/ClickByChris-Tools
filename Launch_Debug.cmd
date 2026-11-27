@echo off
rem ============================================================
rem  Click by Chris Tools - MODE DEMO AVEC CONSOLE
rem  A utiliser si rien ne s'ouvre : la console reste visible
rem  et affiche l'erreur eventuelle. Rien n'est modifie sur le PC.
rem ============================================================
cd /d "%~dp0"
if not exist "%~dp0ClickByChris.ps1" (
    echo Fichier ClickByChris.ps1 introuvable a cote de ce lanceur.
    echo Decompressez tout le dossier avant de lancer l'outil.
    pause
    exit /b 1
)
echo Lancement de ClickByChris en mode demo...
powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File "%~dp0ClickByChris.ps1" -Demo
echo.
echo ClickByChris s'est ferme (code de sortie : %errorlevel%).
echo Si une erreur est affichee au-dessus, faites-en une capture d'ecran.
pause
