@echo off
rem ==========================================================================
rem  CLICK BY CHRIS - CLE DE SECOURS
rem  Menu de depannage a lancer depuis l'invite de commandes du menu de
rem  recuperation de Windows, quand Windows ne demarre plus :
rem    Depannage > Options avancees > Invite de commandes, puis taper
rem    la lettre de la cle (ex : D:) et SECOURS
rem  - le bilan et la sauvegarde des fichiers ne modifient rien sur le PC ;
rem  - toute reparation demande de taper OUI avant de commencer ;
rem  - tout est note dans ClickByChris-Secours\journal.txt sur la cle.
rem  Lance depuis un Windows qui fonctionne (mode test), seuls le bilan et
rem  la sauvegarde sont proposes.
rem  Fichier en ASCII, sans accents : la console de recuperation les
rem  affiche mal. Prepare par Click by Chris Tools.
rem ==========================================================================
setlocal EnableExtensions EnableDelayedExpansion
set "CBC_VERSION=1.0"
title Click by Chris - Cle de secours %CBC_VERSION%
color 1F

set "KEY=%~d0"
set "OUT=%~d0\ClickByChris-Secours"
set "JOURNAL=%~d0\ClickByChris-Secours\journal.txt"
if not exist "%OUT%\" mkdir "%OUT%" >nul 2>&1

rem --- Menu de recuperation de Windows (WinRE / WinPE) ou Windows normal (test)
set "WINPE=0"
reg query "HKLM\SYSTEM\CurrentControlSet\Control\MiniNT" >nul 2>&1 && set "WINPE=1"
set "ADMIN=1"
if "%WINPE%"=="0" fltmc >nul 2>&1 || set "ADMIN=0"
if "%ADMIN%"=="0" goto NeedAdmin

call :Log "Demarrage de la cle de secours v%CBC_VERSION% - menu de recuperation : %WINPE%"

:Start
call :FindWindows
if !NWIN! EQU 0 goto NoWindows
if !NWIN! EQU 1 (
    set "WIN=!WIN1!"
    goto Ready
)
goto ChooseWindows

:Ready
set "CFG=!WIN!\Windows\System32\config"
call :Log "Windows utilise : !WIN!"
goto Menu

rem ==========================================================================
rem  Menu principal
rem ==========================================================================
:Menu
cls
call :Header
call :QuickStatus
echo.
echo   1. Faire le bilan de la panne           (rien n'est modifie)
echo   2. Sauvegarder mes fichiers sur la cle   (rien n'est modifie sur le PC)
if "%WINPE%"=="1" goto MenuRepair
echo.
echo   Les reparations ne sont proposees que dans le menu de recuperation
echo   de Windows : voir LISEZ-MOI.txt sur la cle.
goto MenuEnd
:MenuRepair
echo   3. Revenir a un point de restauration
echo   4. Annuler une mise a jour restee bloquee
echo   5. Verifier et reparer le disque
echo   6. Reparer les fichiers systeme de Windows
echo   7. Reparer le demarrage de Windows
echo   8. Mode sans echec au prochain demarrage
echo   9. Outils avances : registre, BitLocker, explorateur
:MenuEnd
echo.
echo   A. Aide : que faire selon la panne ?
if "%WINPE%"=="1" echo   R. Redemarrer le PC
echo   Q. Quitter
echo.
set "CHOIX="
set /p "CHOIX=  Votre choix puis Entree : "
if /i "!CHOIX!"=="1" goto Bilan
if /i "!CHOIX!"=="2" goto Sauvegarde
if /i "!CHOIX!"=="A" goto Aide
if /i "!CHOIX!"=="Q" goto Quit
if "%WINPE%"=="0" goto Menu
if /i "!CHOIX!"=="3" goto Restore
if /i "!CHOIX!"=="4" goto Revert
if /i "!CHOIX!"=="5" goto Disk
if /i "!CHOIX!"=="6" goto Sfc
if /i "!CHOIX!"=="7" goto Boot
if /i "!CHOIX!"=="8" goto SafeMode
if /i "!CHOIX!"=="9" goto Advanced
if /i "!CHOIX!"=="R" goto Reboot
goto Menu

rem ==========================================================================
rem  1. Bilan de la panne (lecture seule)
rem ==========================================================================
:Bilan
cls
call :Header
echo   BILAN DE LA PANNE - rien n'est modifie sur le PC.
echo   Le resultat est enregistre sur la cle. Patientez 1 a 3 minutes...
echo.
call :NextFolder "%OUT%\Bilan" BDIR
if not exist "!BDIR!\" goto KeyError
set "R=!BDIR!\bilan.txt"
set "D=!BDIR!\details.tmp"
call :Log "Bilan dans !BDIR!"
mkdir "!BDIR!\Journaux" >nul 2>&1
mkdir "!BDIR!\Minidump" >nul 2>&1

echo   - disques et partitions...
call :Section "DISQUES ET PARTITIONS - les lettres changent dans le menu de recuperation"
>"%TEMP%\cbc_dp.txt" echo list disk
>>"%TEMP%\cbc_dp.txt" echo list volume
diskpart /s "%TEMP%\cbc_dp.txt" >>"!D!" 2>&1
call :Section "CHIFFREMENT BITLOCKER"
manage-bde -status >>"!D!" 2>&1

echo   - mises a jour...
call :Section "MISE A JOUR EN ATTENTE"
set "B_PENDING=non"
if exist "!WIN!\Windows\WinSxS\pending.xml" set "B_PENDING=OUI"
if "!B_PENDING!"=="OUI" (
    for %%F in ("!WIN!\Windows\WinSxS\pending.xml") do >>"!D!" echo OUI : pending.xml du %%~tF - une mise a jour n'a pas fini de s'installer.
) else (
    >>"!D!" echo Non : aucune mise a jour en attente.
)
call :Section "DERNIERES MISES A JOUR INSTALLEES - fichiers .mum les plus recents"
set "n=0"
for /f "delims=" %%P in ('dir /a:-d /o:-d /t:c "!WIN!\Windows\servicing\Packages\*.mum" 2^>nul ^| findstr /i /c:".mum"') do (
    if !n! LSS 12 >>"!D!" echo %%P
    set /a n+=1
)

echo   - points de restauration...
call :Section "POINTS DE RESTAURATION - copies instantanees"
dir /a:-d /o:d "!WIN!\System Volume Information\{*}{*}" >>"!D!" 2>&1
call :ProbeSnapshots
set "B_SNAP=!NSNAP!"
if !NSNAP! EQU 0 >>"!D!" echo Aucune copie instantanee lisible.
for /l %%i in (1,1,!NSNAP!) do >>"!D!" echo Copie !SNAPDEV%%i! : registre du !SNAPDATE%%i!

echo   - registre...
call :Section "REGISTRE - une taille de 0 ou tres petite indique un fichier abime"
dir /a "!CFG!" >>"!D!" 2>&1
set "B_HIVEBAD="
for %%H in (SYSTEM SOFTWARE SAM SECURITY DEFAULT) do (
    if exist "!CFG!\%%H" (
        for %%F in ("!CFG!\%%H") do if %%~zF EQU 0 set "B_HIVEBAD=!B_HIVEBAD! %%H"
    ) else (
        set "B_HIVEBAD=!B_HIVEBAD! %%H-absent"
    )
)
call :Section "COPIE AUTOMATIQUE DU REGISTRE - RegBack"
dir /a "!CFG!\RegBack" >>"!D!" 2>&1
call :RegBackInfo
set "B_REGBACK=!RB_STATE!"

echo   - pilotes et ecrans bleus...
call :Section "PILOTES LES PLUS RECENTS - date d'installation"
set "n=0"
for /f "delims=" %%P in ('dir /a:-d /o:-d /t:c "!WIN!\Windows\System32\drivers\*.sys" 2^>nul ^| findstr /i /c:".sys"') do (
    if !n! LSS 15 >>"!D!" echo %%P
    set /a n+=1
)
call :Section "ECRANS BLEUS - fichiers Minidump"
dir /a:-d /o:-d "!WIN!\Windows\Minidump" >>"!D!" 2>&1
if exist "!WIN!\Windows\MEMORY.DMP" (
    for %%F in ("!WIN!\Windows\MEMORY.DMP") do >>"!D!" echo MEMORY.DMP present : %%~zF octets, du %%~tF
)
set "B_DUMPS=0"
for /f "delims=" %%M in ('dir /b /a:-d /o:-d "!WIN!\Windows\Minidump\*.dmp" 2^>nul') do (
    if !B_DUMPS! LSS 5 copy /y "!WIN!\Windows\Minidump\%%M" "!BDIR!\Minidump\" >nul 2>&1
    set /a B_DUMPS+=1
)

echo   - journaux de Windows...
call :Section "REPARATION AUTOMATIQUE DU DEMARRAGE - SrtTrail.txt"
set "B_SRT=non"
if exist "!WIN!\Windows\System32\LogFiles\Srt\SrtTrail.txt" (
    set "B_SRT=oui"
    copy /y "!WIN!\Windows\System32\LogFiles\Srt\SrtTrail.txt" "!BDIR!\" >nul 2>&1
    type "!WIN!\Windows\System32\LogFiles\Srt\SrtTrail.txt" >>"!D!" 2>&1
) else (
    >>"!D!" echo Aucun rapport de reparation automatique.
)
set "EVT=!WIN!\Windows\System32\winevt\Logs"
if "%WINPE%"=="1" (
    for %%E in (System Application Setup) do copy /y "!EVT!\%%E.evtx" "!BDIR!\Journaux\" >nul 2>&1
) else (
    for %%E in (System Application Setup) do wevtutil epl %%E "!BDIR!\Journaux\%%E.evtx" >nul 2>&1
)
if "%WINPE%"=="1" copy /y "!EVT!\Microsoft-Windows-WindowsUpdateClient%%4Operational.evtx" "!BDIR!\Journaux\" >nul 2>&1
set "CBSSIZE="
if exist "!WIN!\Windows\Logs\CBS\CBS.log" (
    for %%F in ("!WIN!\Windows\Logs\CBS\CBS.log") do set "CBSSIZE=%%~zF"
)
if defined CBSSIZE if "!CBSSIZE:~8!"=="" copy /y "!WIN!\Windows\Logs\CBS\CBS.log" "!BDIR!\Journaux\" >nul 2>&1

echo   - comptes et demarrage...
call :Section "COMPTES UTILISATEURS"
for /d %%U in ("!WIN!\Users\*") do if exist "%%U\NTUSER.DAT" >>"!D!" echo %%~nxU
call :Section "CONFIGURATION DU DEMARRAGE"
bcdedit /enum >>"!D!" 2>&1
call :FreeMB !WIN! B_FREE
if not defined B_FREE set "B_FREE=?"

rem --- Resume en tete du rapport
>"!R!" echo CLICK BY CHRIS - BILAN DE LA CLE DE SECOURS v%CBC_VERSION%
>>"!R!" echo Date : %date% %time:~0,8%
if "%WINPE%"=="1" (>>"!R!" echo Lance depuis : menu de recuperation de Windows) else (>>"!R!" echo Lance depuis : Windows - mode test)
>>"!R!" echo.
>>"!R!" echo ==== RESUME ====
>>"!R!" echo Windows trouve sur ........ !WIN!   - espace libre : !B_FREE! Mo
>>"!R!" echo Mise a jour en attente .... !B_PENDING!
>>"!R!" echo Points de restauration .... !B_SNAP! copie(s) lisible(s)
>>"!R!" echo Copie du registre ......... !B_REGBACK!
if defined B_HIVEBAD >>"!R!" echo Registre abime ............ !B_HIVEBAD!
>>"!R!" echo Ecrans bleus enregistres .. !B_DUMPS!
>>"!R!" echo Reparation automatique .... !B_SRT!
type "!D!" >>"!R!" 2>nul
del /f /q "!D!" >nul 2>&1

cls
call :Header
echo   BILAN TERMINE
echo.
echo   Windows trouve sur ........ !WIN!   - espace libre : !B_FREE! Mo
echo   Mise a jour en attente .... !B_PENDING!
echo   Points de restauration .... !B_SNAP!
echo   Copie du registre ......... !B_REGBACK!
if defined B_HIVEBAD echo   Registre abime ............ !B_HIVEBAD!
echo   Ecrans bleus enregistres .. !B_DUMPS!
echo   Reparation automatique .... !B_SRT!
echo.
echo   CE QUE JE CONSEILLE :
echo   - d'abord, sauvegardez vos fichiers : choix 2 du menu ;
if "!B_PENDING!"=="OUI" echo   - une mise a jour est restee bloquee : choix 4, puis redemarrez ;
if !B_SNAP! GTR 0 echo   - des points de restauration existent : choix 3 ;
if defined B_HIVEBAD echo   - un fichier du registre est abime : choix 9, puis registre ;
if !B_DUMPS! GTR 0 echo   - des ecrans bleus ont ete enregistres : envoyez le bilan a Click by Chris ;
echo   - rien ne marche ? envoyez le dossier du bilan a Click by Chris.
echo.
echo   Bilan enregistre dans : !BDIR!
call :Log "Bilan termine : attente !B_PENDING!, points !B_SNAP!, RegBack !B_REGBACK!, ecrans bleus !B_DUMPS!"
call :Pause
goto Menu

rem ==========================================================================
rem  2. Sauvegarde des fichiers personnels (copie vers la cle)
rem ==========================================================================
:Sauvegarde
cls
call :Header
echo   SAUVEGARDE DE VOS FICHIERS SUR LA CLE
echo   Rien n'est modifie sur le PC : les fichiers sont seulement copies.
echo.
call :ChooseUser
if errorlevel 1 goto Menu
set "UPATH=!WIN!\Users\!SELUSER!"
echo.
echo   Calcul de la taille des dossiers de !SELUSER!, patientez...
set "NB=0"
call :AddFolder "Desktop" "Bureau"
call :AddFolder "Documents" "Documents"
call :AddFolder "Pictures" "Images"
call :AddFolder "Videos" "Videos"
call :AddFolder "Music" "Musique"
call :AddFolder "Downloads" "Telechargements"
call :AddFolder "Favorites" "Favoris"
for /d %%O in ("!UPATH!\OneDrive*") do call :AddFolder "%%~nxO" "%%~nxO"
if !NB! EQU 0 (
    echo   Aucun dossier a sauvegarder pour ce compte.
    call :Pause
    goto Menu
)

:BackupShow
cls
call :Header
echo   SAUVEGARDE DE !SELUSER! VERS LA CLE %KEY%
echo.
set "TOT=0"
for /l %%i in (1,1,!NB!) do (
    set "MARK=[ ]"
    if "!BSEL%%i!"=="1" set "MARK=[X]"
    if "!BSEL%%i!"=="1" set /a TOT+=BMB%%i
    call :Pad "!BDST%%i!" 30 PADNAME
    if defined BMB%%i (echo     %%i. !MARK! !PADNAME! !BMB%%i! Mo) else (echo     %%i. !MARK! !PADNAME! taille inconnue)
)
call :FreeMB %KEY% KFREE
echo.
if defined KFREE (echo   Total coche : !TOT! Mo   -   place libre sur la cle : !KFREE! Mo) else (echo   Total coche : !TOT! Mo   -   place libre sur la cle : inconnue)
if defined KFREE if !TOT! GTR !KFREE! echo   ATTENTION : pas assez de place. Decochez des dossiers ou prenez une cle plus grande.
echo.
echo   Tapez un numero pour cocher ou decocher un dossier.
echo   C = commencer la copie        R = retour au menu
echo.
set "CHOIX="
set /p "CHOIX=  Votre choix : "
if /i "!CHOIX!"=="R" goto Menu
if /i "!CHOIX!"=="C" goto BackupRun
for /l %%i in (1,1,!NB!) do (
    if "!CHOIX!"=="%%i" (
        if "!BSEL%%i!"=="1" (set "BSEL%%i=0") else (set "BSEL%%i=1")
    )
)
goto BackupShow

:BackupRun
if !TOT! EQU 0 goto BackupShow
if not defined KFREE goto BackupGo
if !TOT! GTR !KFREE! (
    echo.
    echo   Pas assez de place sur la cle : decochez des dossiers.
    call :Pause
    goto BackupShow
)
:BackupGo
call :NextFolder "%OUT%\Sauvegarde-!SELUSER!" BKDIR
if not exist "!BKDIR!\" goto KeyError
call :Log "Sauvegarde de !SELUSER! vers !BKDIR! - !TOT! Mo"
cls
call :Header
call :WarnPower
echo   Copie en cours vers !BKDIR!
set "BERR=0"
for /l %%i in (1,1,!NB!) do (
    if "!BSEL%%i!"=="1" (
        echo.
        echo   ---- !BDST%%i! ----
        robocopy "!UPATH!\!BSRC%%i!" "!BKDIR!\!BDST%%i!" /E /XJ /R:1 /W:1 /COPY:DAT /DCOPY:T /NP /NDL /NJH /TEE /LOG+:"!BKDIR!\copie.log"
        if errorlevel 8 set /a BERR+=1
    )
)
echo.
echo   ==========================================================================
if !BERR! EQU 0 (
    echo   SAUVEGARDE TERMINEE.
) else (
    echo   SAUVEGARDE TERMINEE AVEC DES ERREURS dans !BERR! dossier[s].
    echo   Certains fichiers n'ont pas pu etre copies : voir copie.log.
    echo   Sur une cle FAT32, les fichiers de plus de 4 Go ne passent pas.
)
echo   Vos fichiers sont dans : !BKDIR!
call :Log "Sauvegarde terminee, dossiers en erreur : !BERR!"
call :Pause
goto Menu

rem ==========================================================================
rem  3. Point de restauration
rem ==========================================================================
:Restore
cls
call :Header
echo   REVENIR A UN POINT DE RESTAURATION
echo.
echo   L'assistant de Windows va s'ouvrir. Choisissez un point de restauration
echo   date d'AVANT le probleme, puis suivez les etapes.
echo   Vos documents, photos et fichiers ne sont pas touches : seuls Windows,
echo   les programmes et les pilotes reviennent en arriere.
echo.
call :WarnPower
call :Confirm
if errorlevel 1 goto Menu
call :Log "Point de restauration : rstrui /offline:!WIN!\Windows=active"
start "" /wait rstrui.exe /offline:!WIN!\Windows=active
echo.
echo   L'assistant est ferme. Si la restauration a reussi, redemarrez le PC
echo   avec le choix R du menu.
call :Pause
goto Menu

rem ==========================================================================
rem  4. Annuler une mise a jour bloquee
rem ==========================================================================
:Revert
cls
call :Header
echo   ANNULER UNE MISE A JOUR RESTEE BLOQUEE
echo.
if exist "!WIN!\Windows\WinSxS\pending.xml" goto RevertFound
echo   Aucune mise a jour en attente n'a ete trouvee. Vous pouvez essayer quand meme.
goto RevertText
:RevertFound
echo   Une mise a jour en attente a ete trouvee : c'est souvent elle qui bloque
echo   le demarrage - ecran bleu, redemarrages en boucle...
:RevertText
echo.
echo   Windows va annuler la mise a jour qui n'a pas fini de s'installer.
echo   Au redemarrage, un ecran peut afficher "Annulation des modifications" :
echo   laissez-le finir, meme si c'est long.
echo.
call :WarnPower
call :Confirm
if errorlevel 1 goto Menu
call :Log "DISM RevertPendingActions sur !WIN!"
set "SCR=!WIN!\CbcScratch"
mkdir "!SCR!" >nul 2>&1
dism /Image:!WIN!\ /Cleanup-Image /RevertPendingActions /ScratchDir:"!SCR!"
set "RC=!errorlevel!"
if exist "!WIN!\CbcScratch\" rmdir /s /q "!WIN!\CbcScratch" >nul 2>&1
echo.
if "!RC!"=="0" (
    echo   TERMINE. Redemarrez le PC : choix R du menu.
    echo   Si Windows redemarre, mettez les mises a jour en pause une semaine.
) else (
    echo   DISM a renvoye le code !RC!. Essayez ensuite le choix 3 - point de
    echo   restauration - ou, dans le menu bleu : Depannage, Options avancees,
    echo   Desinstaller des mises a jour.
)
call :Log "DISM RevertPendingActions : code !RC!"
call :Pause
goto Menu

rem ==========================================================================
rem  5. Disque
rem ==========================================================================
:Disk
cls
call :Header
echo   VERIFIER ET REPARER LE DISQUE !WIN!
echo.
echo   1. Verification rapide : repare les erreurs du systeme de fichiers
echo      - quelques minutes
echo   2. Verification complete : cherche aussi les secteurs abimes
echo      - peut durer plusieurs heures sur un gros disque
echo   R. Retour
echo.
set "CHOIX="
set /p "CHOIX=  Votre choix : "
set "CHK="
if "!CHOIX!"=="1" set "CHK=/f"
if "!CHOIX!"=="2" set "CHK=/r"
if not defined CHK goto Menu
call :WarnPower
call :Confirm
if errorlevel 1 goto Menu
call :Log "chkdsk !WIN! !CHK!"
chkdsk !WIN! !CHK!
set "RC=!errorlevel!"
echo.
if "!RC!"=="0" echo   Aucune erreur trouvee.
if "!RC!"=="1" echo   Des erreurs ont ete trouvees et reparees.
if "!RC!"=="2" echo   Verification terminee - nettoyage effectue.
if "!RC!"=="3" echo   Le disque n'a pas pu etre verifie : il est peut-etre en panne.
call :Log "chkdsk : code !RC!"
call :Pause
goto Menu

rem ==========================================================================
rem  6. Fichiers systeme
rem ==========================================================================
:Sfc
cls
call :Header
echo   REPARER LES FICHIERS SYSTEME DE WINDOWS
echo.
echo   SFC compare les fichiers de Windows a leur version d'origine et remplace
echo   ceux qui sont abimes. Comptez 10 a 30 minutes.
echo.
call :WarnPower
call :Confirm
if errorlevel 1 goto Menu
call :Log "sfc /scannow /offbootdir=!WIN!\ /offwindir=!WIN!\Windows"
sfc /scannow /offbootdir=!WIN!\ /offwindir=!WIN!\Windows
set "RC=!errorlevel!"
echo.
echo   SFC est termine - code !RC!. Lisez le message ci-dessus.
call :Log "sfc : code !RC!"
call :Pause
goto Menu

rem ==========================================================================
rem  7. Demarrage
rem ==========================================================================
:Boot
cls
call :Header
echo   REPARER LE DEMARRAGE DE WINDOWS
echo.
echo   Recree les fichiers de demarrage de Windows sur la partition systeme.
echo   Utile si le PC affiche "aucun systeme d'exploitation", un ecran noir,
echo   ou une erreur de demarrage - BCD, winload.
echo.
call :Confirm
if errorlevel 1 goto Menu
call :Log "bcdboot !WIN!\Windows"
bcdboot !WIN!\Windows
set "RC=!errorlevel!"
echo.
if "!RC!"=="0" (echo   TERMINE : fichiers de demarrage recrees. Redemarrez le PC.) else (echo   bcdboot a renvoye le code !RC!.)
call :Log "bcdboot : code !RC!"
call :Pause
goto Menu

rem ==========================================================================
rem  8. Mode sans echec
rem ==========================================================================
:SafeMode
cls
call :Header
echo   MODE SANS ECHEC
echo.
echo   Windows demarre avec le minimum : pratique pour desinstaller un
echo   programme ou un pilote qui fait planter le PC.
echo.
echo   1. Demarrer en mode sans echec au prochain demarrage
echo   2. Demarrer en mode sans echec avec Internet
echo   3. Revenir au demarrage normal - a faire une fois le probleme regle
echo   R. Retour
echo.
set "CHOIX="
set /p "CHOIX=  Votre choix : "
set "SBMODE="
if "!CHOIX!"=="1" set "SBMODE=minimal"
if "!CHOIX!"=="2" set "SBMODE=network"
if "!CHOIX!"=="3" goto SafeModeOff
if not defined SBMODE goto Menu
bcdedit /set {default} safeboot !SBMODE!
if errorlevel 1 goto SafeModeError
call :Log "Mode sans echec active : !SBMODE!"
echo.
echo   Au prochain demarrage, Windows sera en mode sans echec.
echo   Pour revenir au demarrage normal : relancez SECOURS, choix 8 puis 3,
echo   ou dans Windows : touches Windows + R, msconfig, onglet Demarrer.
call :Pause
goto Menu

:SafeModeOff
bcdedit /deletevalue {default} safeboot >nul 2>&1
call :Log "Retour au demarrage normal"
echo.
echo   Windows redemarrera normalement.
call :Pause
goto Menu

:SafeModeError
echo.
echo   ERREUR : la configuration du demarrage n'a pas pu etre modifiee.
echo   Essayez d'abord le choix 7 - reparer le demarrage.
call :Pause
goto Menu

rem ==========================================================================
rem  9. Outils avances
rem ==========================================================================
:Advanced
cls
call :Header
echo   OUTILS AVANCES
echo.
echo   1. Voir les copies du registre           (rien n'est modifie)
echo   2. Remettre le registre depuis la copie automatique - RegBack
echo   3. Remettre le registre depuis un point de restauration
echo   4. Annuler : remettre le registre d'avant
echo   5. Deverrouiller un disque chiffre BitLocker
echo   6. Ouvrir un explorateur de fichiers      (Bloc-notes, Fichier, Ouvrir)
echo   7. Voir les disques et leurs lettres
echo   8. Ouvrir une autre invite de commandes
echo   R. Retour
echo.
set "CHOIX="
set /p "CHOIX=  Votre choix : "
if "!CHOIX!"=="1" goto RegList
if "!CHOIX!"=="2" goto RegFromRegBack
if "!CHOIX!"=="3" goto RegFromSnap
if "!CHOIX!"=="4" goto RegUndo
if "!CHOIX!"=="5" goto BitLocker
if "!CHOIX!"=="6" goto Explorer
if "!CHOIX!"=="7" goto Volumes
if "!CHOIX!"=="8" (
    start "Invite de commandes" cmd.exe /k "echo Tapez EXIT pour fermer cette fenetre."
    goto Advanced
)
goto Menu

:RegList
cls
call :Header
echo   COPIES DU REGISTRE DISPONIBLES
echo.
call :RegBackInfo
echo   Copie automatique - RegBack : !RB_STATE!
echo.
echo   Recherche des points de restauration...
call :ProbeSnapshots
if !NSNAP! EQU 0 echo   Aucun point de restauration lisible.
for /l %%i in (1,1,!NSNAP!) do echo   Point de restauration %%i : registre du !SNAPDATE%%i!
echo.
echo   Copies faites par cette cle - registre d'avant une restauration :
set "n=0"
for /d %%S in ("!CFG!\CbcAvant-*") do (
    set /a n+=1
    echo     %%~nxS : %%~tS
)
if !n! EQU 0 echo     aucune
call :Pause
goto Advanced

:RegFromRegBack
cls
call :Header
echo   REMETTRE LE REGISTRE DEPUIS LA COPIE AUTOMATIQUE - RegBack
echo.
call :RegBackInfo
if not "!RB_OK!"=="1" (
    echo   La copie automatique est vide ou absente : impossible.
    echo   Elle n'existe que si la copie du registre avait ete activee
    echo   - Click by Chris Tools, page Depannage, Pret en cas de panne.
    call :Pause
    goto Advanced
)
echo   Copie trouvee : !RB_STATE!
echo.
echo   Le registre actuel sera d'abord copie dans un dossier CbcAvant, pour
echo   pouvoir revenir en arriere avec le choix 4.
echo   Les programmes installes et les reglages changes depuis cette date
echo   peuvent etre perdus.
echo.
call :WarnPower
call :Confirm
if errorlevel 1 goto Advanced
call :RegSaveCurrent
if errorlevel 1 goto Advanced
call :Log "Registre remis depuis RegBack - !RB_STATE!"
robocopy "!CFG!\RegBack" "!CFG!" SYSTEM SOFTWARE SAM SECURITY DEFAULT /IS /IT /R:0 /W:0 /NP /NJH /NJS /NDL
if errorlevel 8 (
    echo   ERREUR pendant la copie : le registre d'avant est dans !SAVEDIR!.
    call :Log "Erreur pendant la copie depuis RegBack"
) else (
    echo   TERMINE. Redemarrez le PC : choix R du menu principal.
    echo   Si c'est pire, revenez ici et utilisez le choix 4 pour annuler.
)
call :Pause
goto Advanced

:RegFromSnap
cls
call :Header
echo   REMETTRE LE REGISTRE DEPUIS UN POINT DE RESTAURATION
echo.
echo   A utiliser seulement si le choix 3 du menu principal - assistant de
echo   restauration - n'a pas fonctionne.
echo.
echo   Recherche des points de restauration...
call :ProbeSnapshots
if !NSNAP! EQU 0 (
    echo   Aucun point de restauration lisible sur ce PC.
    call :Pause
    goto Advanced
)
for /l %%i in (1,1,!NSNAP!) do echo     %%i. Point de restauration avec le registre du !SNAPDATE%%i!
if !NWIN! GTR 1 echo   Attention : plusieurs Windows sur ce PC, verifiez bien les dates.
echo.
set "CHOIX="
set /p "CHOIX=  Numero du point a utiliser - R pour retour : "
set "SDEV="
for /l %%i in (1,1,!NSNAP!) do if "!CHOIX!"=="%%i" (
    set "SDEV=!SNAPDEV%%i!"
    set "SDATE=!SNAPDATE%%i!"
)
if not defined SDEV goto Advanced
echo.
echo   Le registre du !SDATE! va remplacer le registre actuel.
echo   Le registre actuel sera d'abord copie dans un dossier CbcAvant.
echo.
call :WarnPower
call :Confirm
if errorlevel 1 goto Advanced
call :RegSaveCurrent
if errorlevel 1 goto Advanced
call :LinkBase
set "LNK=!LNKBASE!R"
if exist "!LNK!" rmdir "!LNK!" >nul 2>&1
mklink /d "!LNK!" "\\?\GLOBALROOT\Device\HarddiskVolumeShadowCopy!SDEV!\" >nul 2>&1
if not exist "!LNK!\Windows\System32\config\SYSTEM" (
    echo   ERREUR : impossible d'ouvrir ce point de restauration.
    rmdir "!LNK!" >nul 2>&1
    if exist "!WIN!\CbcLiens\" rmdir "!WIN!\CbcLiens" >nul 2>&1
    call :Pause
    goto Advanced
)
call :Log "Registre remis depuis le point de restauration du !SDATE! - copie !SDEV!"
robocopy "!LNK!\Windows\System32\config" "!CFG!" SYSTEM SYSTEM.LOG1 SYSTEM.LOG2 SOFTWARE SOFTWARE.LOG1 SOFTWARE.LOG2 SAM SAM.LOG1 SAM.LOG2 SECURITY SECURITY.LOG1 SECURITY.LOG2 DEFAULT DEFAULT.LOG1 DEFAULT.LOG2 COMPONENTS COMPONENTS.LOG1 COMPONENTS.LOG2 DRIVERS DRIVERS.LOG1 DRIVERS.LOG2 /IS /IT /R:0 /W:0 /NP /NJH /NJS /NDL
set "RC=!errorlevel!"
rmdir "!LNK!" >nul 2>&1
if exist "!WIN!\CbcLiens\" rmdir "!WIN!\CbcLiens" >nul 2>&1
if !RC! GEQ 8 (
    echo   ERREUR pendant la copie : le registre d'avant est dans !SAVEDIR!.
    call :Log "Erreur pendant la copie depuis le point de restauration"
) else (
    echo   TERMINE. Redemarrez le PC : choix R du menu principal.
    echo   Si c'est pire, revenez ici et utilisez le choix 4 pour annuler.
)
call :Pause
goto Advanced

:RegUndo
cls
call :Header
echo   ANNULER : REMETTRE LE REGISTRE D'AVANT
echo.
set "n=0"
for /d %%S in ("!CFG!\CbcAvant-*") do (
    set /a n+=1
    set "UNDO!n!=%%~nxS"
    echo     !n!. %%~nxS - copie du %%~tS
)
if !n! EQU 0 (
    echo   Aucune copie faite par cette cle sur ce PC.
    call :Pause
    goto Advanced
)
echo.
set "CHOIX="
set /p "CHOIX=  Numero de la copie a remettre - R pour retour : "
set "UNDODIR="
for /l %%i in (1,1,!n!) do if "!CHOIX!"=="%%i" set "UNDODIR=!UNDO%%i!"
if not defined UNDODIR goto Advanced
call :WarnPower
call :Confirm
if errorlevel 1 goto Advanced
call :Log "Registre remis depuis !UNDODIR!"
robocopy "!CFG!\!UNDODIR!" "!CFG!" *.* /IS /IT /R:0 /W:0 /NP /NJH /NJS /NDL
if errorlevel 8 (echo   ERREUR pendant la copie.) else (echo   TERMINE. Redemarrez le PC : choix R du menu principal.)
call :Pause
goto Advanced

:BitLocker
cls
call :Header
echo   DEVERROUILLER UN DISQUE CHIFFRE BITLOCKER
echo.
manage-bde -status | more
echo.
set "NKEYS=0"
for %%K in ("%KEY%\BitLocker\*.txt") do set /a NKEYS+=1
if !NKEYS! GTR 0 echo   1. Utiliser la cle de recuperation enregistree sur cette cle USB
echo   2. Taper la cle de recuperation - 48 chiffres
echo   R. Retour
echo.
echo   Ou trouver la cle ? Sur un autre appareil : aka.ms/myrecoverykey
echo   - compte Microsoft - ou sur le papier ou vous l'avez notee.
echo.
set "CHOIX="
set /p "CHOIX=  Votre choix : "
if "!CHOIX!"=="1" if !NKEYS! GTR 0 goto BitLockerAuto
if "!CHOIX!"=="2" goto BitLockerManual
if not defined WIN goto NoWindows
goto Advanced

:BitLockerAuto
echo.
echo   Essai des cles enregistrees sur cette cle USB...
set "UNLOCKED=0"
for %%K in ("%KEY%\BitLocker\*.txt") do (
    for /f "tokens=1,* delims==" %%a in ('findstr /b /c:"CLE=" "%%~fK"') do (
        for %%L in (C D E F G H I J K L M N O P Q R S T U V W Y Z) do (
            manage-bde -unlock %%L: -RecoveryPassword %%b >nul 2>&1
            if not errorlevel 1 (
                set "UNLOCKED=1"
                echo   Disque %%L: deverrouille.
            )
        )
    )
)
if "!UNLOCKED!"=="1" (
    call :Log "BitLocker : disque deverrouille avec une cle enregistree"
    echo   Recherche de Windows...
    call :Pause
    goto Start
)
echo   Aucune cle enregistree n'a fonctionne.
call :Pause
goto BitLocker

:BitLockerManual
echo.
set "BLL="
set /p "BLL=  Lettre du disque verrouille, par exemple C : "
set "BLL=!BLL::=!"
if not defined BLL goto BitLocker
set "BLK="
set /p "BLK=  Cle de recuperation avec les tirets : "
if not defined BLK goto BitLocker
manage-bde -unlock !BLL!: -RecoveryPassword !BLK!
if errorlevel 1 (
    echo   Echec : verifiez la lettre et la cle.
    call :Pause
    goto BitLocker
)
call :Log "BitLocker : disque !BLL!: deverrouille"
echo   Disque deverrouille. Recherche de Windows...
call :Pause
goto Start

:Explorer
cls
call :Header
echo   EXPLORATEUR DE FICHIERS
echo.
echo   Le Bloc-notes va s'ouvrir. Faites Fichier, Ouvrir, puis en bas
echo   choisissez "Tous les fichiers". Vous pouvez parcourir les disques et
echo   copier ou coller des fichiers avec un clic droit.
echo   Fermez le Bloc-notes pour revenir ici.
start "" /wait notepad.exe
goto Advanced

:Volumes
cls
call :Header
echo   DISQUES ET LETTRES
echo.
>"%TEMP%\cbc_dp.txt" echo list disk
>>"%TEMP%\cbc_dp.txt" echo list volume
diskpart /s "%TEMP%\cbc_dp.txt"
call :Pause
goto Advanced

rem ==========================================================================
rem  Aide
rem ==========================================================================
:Aide
cls
call :Header
echo   QUE FAIRE SELON LA PANNE ?
echo.
echo   Toujours commencer par 1 - bilan - puis 2 - sauvegarde de vos fichiers.
echo.
echo   * Redemarrages en boucle ou ecran bleu juste apres une mise a jour :
echo       choix 4, redemarrer. Si ca ne suffit pas : choix 3, un point de
echo       restauration d'avant la mise a jour. Autre solution dans le menu
echo       bleu : Depannage, Options avancees, Desinstaller des mises a jour.
echo   * Ecran bleu INACCESSIBLE_BOOT_DEVICE : choix 4, puis 5, puis 3.
echo   * Ecran noir ou "aucun systeme d'exploitation" : choix 7.
echo   * Windows plante pendant le demarrage : choix 8, mode sans echec.
echo   * Aucun Windows trouve : disque chiffre - choix 9 puis 5 - ou disque
echo       en panne : ne forcez pas, contactez Click by Chris.
echo.
echo   Ne jamais eteindre le PC pendant une reparation.
echo.
echo   Click by Chris : chris.clickby@gmail.com - discord.gg/c4jUPmvc7p
echo   Envoyez le dossier du dernier bilan : il aide a comprendre la panne.
call :Pause
goto Menu

rem ==========================================================================
rem  Fin
rem ==========================================================================
:Reboot
call :Confirm
if errorlevel 1 goto Menu
call :Log "Redemarrage"
wpeutil reboot >nul 2>&1
echo.
echo   Si le PC ne redemarre pas : tapez Q, puis EXIT, puis cliquez sur Continuer.
call :Pause
goto Menu

:Quit
call :Log "Fin"
echo.
if "%WINPE%"=="1" echo   Tapez EXIT pour revenir au menu bleu de Windows.
endlocal
exit /b 0

:NeedAdmin
echo.
echo   Ce menu doit etre lance en administrateur.
echo   Clic droit sur SECOURS.cmd, puis "Executer en tant qu'administrateur".
echo.
pause
exit /b 1

:NoWindows
cls
call :Header
echo   AUCUN WINDOWS TROUVE SUR CE PC
echo.
echo   Causes possibles :
echo   - le disque est chiffre avec BitLocker : choix 1 ;
echo   - le disque n'est pas reconnu ou est en panne ;
echo   - le pilote du disque manque dans le menu de recuperation - souvent les
echo     PC avec Intel RST ou RAID : contactez Click by Chris.
echo.
echo   1. Deverrouiller un disque chiffre BitLocker
echo   2. Voir les disques et leurs lettres
echo   3. Chercher Windows a nouveau
echo   Q. Quitter
echo.
set "WIN="
set "CHOIX="
set /p "CHOIX=  Votre choix : "
if "!CHOIX!"=="1" goto BitLockerFromNoWin
if "!CHOIX!"=="2" (
    >"%TEMP%\cbc_dp.txt" echo list disk
    >>"%TEMP%\cbc_dp.txt" echo list volume
    diskpart /s "%TEMP%\cbc_dp.txt"
    call :Pause
    goto NoWindows
)
if "!CHOIX!"=="3" goto Start
if /i "!CHOIX!"=="Q" goto Quit
goto NoWindows

:BitLockerFromNoWin
set "CFG="
goto BitLocker

:ChooseWindows
cls
call :Header
echo   PLUSIEURS WINDOWS TROUVES
echo.
for /l %%i in (1,1,!NWIN!) do (
    call :WinUsers "!WIN%%i!" WUSERS
    echo     %%i. !WIN%%i!   comptes : !WUSERS!
)
echo.
set "CHOIX="
set /p "CHOIX=  Numero du Windows a reparer : "
set "WIN="
for /l %%i in (1,1,!NWIN!) do if "!CHOIX!"=="%%i" set "WIN=!WIN%%i!"
if not defined WIN goto ChooseWindows
goto Ready

:KeyError
echo.
echo   ERREUR : impossible d'ecrire sur la cle %KEY%.
echo   Elle est peut-etre pleine ou protegee en ecriture.
call :Pause
goto Menu

rem ==========================================================================
rem  Sous-programmes
rem ==========================================================================
:Header
echo  ============================================================================
echo   CLICK BY CHRIS - CLE DE SECOURS  v%CBC_VERSION%
if "%WINPE%"=="1" (echo   Menu de recuperation de Windows) else (echo   MODE TEST : Windows fonctionne, seuls le bilan et la sauvegarde sont proposes)
if defined WIN echo   Windows trouve sur !WIN!  -  cle de secours : %KEY%
echo  ============================================================================
exit /b 0

:QuickStatus
set "QS_PENDING=non"
if exist "!WIN!\Windows\WinSxS\pending.xml" set "QS_PENDING=OUI, voir choix 4"
call :RegBackInfo
set "QS_SNAP=aucun trouve"
for /f "delims=" %%S in ('dir /b /a:-d "!WIN!\System Volume Information\{*}{*}" 2^>nul') do set "QS_SNAP=oui, voir choix 3"
set "QS_DUMPS=0"
for %%M in ("!WIN!\Windows\Minidump\*.dmp") do set /a QS_DUMPS+=1
echo.
echo   Mise a jour en attente : !QS_PENDING!
if "%WINPE%"=="1" echo   Points de restauration : !QS_SNAP!
echo   Copie du registre ..... : !RB_STATE!
echo   Ecrans bleus ........... : !QS_DUMPS!
exit /b 0

:RegBackInfo
rem Copie automatique du registre : les 5 fichiers doivent exister et ne pas etre vides
set "RB_OK=0"
set "RB_STATE=non"
if not defined CFG exit /b 0
for %%H in (SYSTEM SOFTWARE SAM SECURITY DEFAULT) do if not exist "!CFG!\RegBack\%%H" exit /b 0
set "RB_STATE=non - copie vide, elle n'etait pas activee"
for %%H in (SYSTEM SOFTWARE SAM SECURITY DEFAULT) do (
    for %%F in ("!CFG!\RegBack\%%H") do if %%~zF EQU 0 exit /b 0
)
for %%F in ("!CFG!\RegBack\SYSTEM") do set "RB_STATE=oui, du %%~tF"
set "RB_OK=1"
exit /b 0

:FindWindows
set "NWIN=0"
for %%L in (C D E F G H I J K L M N O P Q R S T U V W Y Z) do (
    if /i not "%%L:"=="%KEY%" if exist "%%L:\Windows\System32\config\SYSTEM" (
        set /a NWIN+=1
        set "WIN!NWIN!=%%L:"
    )
)
exit /b 0

:WinUsers
set "WU_LIST="
for /d %%U in ("%~1\Users\*") do if exist "%%U\NTUSER.DAT" set "WU_LIST=!WU_LIST! %%~nxU"
if not defined WU_LIST set "WU_LIST= aucun"
set "%~2=!WU_LIST:~1!"
exit /b 0

:ChooseUser
set "NU=0"
for /d %%U in ("!WIN!\Users\*") do (
    if exist "%%U\NTUSER.DAT" (
        set "UN=%%~nxU"
        if /i not "!UN:~0,11!"=="defaultuser" (
            set /a NU+=1
            set "USER!NU!=%%~nxU"
        )
    )
)
if !NU! EQU 0 (
    echo   Aucun compte utilisateur trouve sur !WIN!.
    call :Pause
    exit /b 1
)
echo   Comptes trouves sur ce PC :
for /l %%i in (1,1,!NU!) do echo     %%i. !USER%%i!
echo.
set "CHOIX="
set /p "CHOIX=  Numero du compte a sauvegarder - Entree = 1, R = retour : "
if /i "!CHOIX!"=="R" exit /b 1
if not defined CHOIX set "CHOIX=1"
set "SELUSER="
for /l %%i in (1,1,!NU!) do if "!CHOIX!"=="%%i" set "SELUSER=!USER%%i!"
if not defined SELUSER exit /b 1
exit /b 0

:AddFolder
if not exist "!UPATH!\%~1\" exit /b 0
set /a NB+=1
set "BSRC!NB!=%~1"
set "BDST!NB!=%~2"
set "BSEL!NB!=1"
call :FolderMB "!UPATH!\%~1" BMB!NB!
exit /b 0

:FolderMB
rem Taille d'un dossier en Mo, via une simulation de copie (robocopy /L)
set "%~2="
if not exist "%~1\" exit /b 0
set "FM_B="
set "FM_N=0"
for /f "tokens=1,* delims=:" %%a in ('robocopy "%~1" "%TEMP%\cbc_vide" /L /E /XJ /R:0 /W:0 /NJH /NFL /NDL /NC /NS /NP /BYTES 2^>nul ^| findstr /r /c:":  *[0-9]"') do (
    set /a FM_N+=1
    if !FM_N! EQU 3 for /f "tokens=1" %%c in ("%%b") do set "FM_B=%%c"
)
call :BytesToMB "!FM_B!" %~2
exit /b 0

:FreeMB
rem Place libre d'un lecteur en Mo (derniere ligne de DIR)
set "FR_B="
for /f "tokens=3" %%a in ('dir /-c /a "%~1\" 2^>nul') do set "FR_B=%%a"
call :BytesToMB "!FR_B!" %~2
exit /b 0

:BytesToMB
rem Octets (texte, sans limite de taille) vers Mo entiers ; vide si illisible
set "%~2="
set "BM_B=%~1"
if not defined BM_B exit /b 0
for /f "delims=0123456789" %%x in ("!BM_B!") do exit /b 0
set "%~2=0"
if "!BM_B:~6!"=="" exit /b 0
set "%~2=!BM_B:~0,-6!"
exit /b 0

:LinkBase
rem Dossier pour les liens vers les points de restauration
set "LNKBASE=%TEMP%\cbcsnap"
if exist "%TEMP%\cbclinktest" rmdir "%TEMP%\cbclinktest" >nul 2>&1
mklink /d "%TEMP%\cbclinktest" "%TEMP%" >nul 2>&1
if exist "%TEMP%\cbclinktest" (
    rmdir "%TEMP%\cbclinktest" >nul 2>&1
    exit /b 0
)
mkdir "!WIN!\CbcLiens" >nul 2>&1
set "LNKBASE=!WIN!\CbcLiens\snap"
exit /b 0

:ProbeSnapshots
rem Points de restauration lisibles : liens temporaires vers les copies
rem instantanees (supprimes aussitot, rien n'est modifie)
set "NSNAP=0"
call :LinkBase
for /l %%N in (1,1,40) do (
    if exist "!LNKBASE!%%N" rmdir "!LNKBASE!%%N" >nul 2>&1
    mklink /d "!LNKBASE!%%N" "\\?\GLOBALROOT\Device\HarddiskVolumeShadowCopy%%N\" >nul 2>&1
    if exist "!LNKBASE!%%N\Windows\System32\config\SOFTWARE" (
        set /a NSNAP+=1
        set "SNAPDEV!NSNAP!=%%N"
        for %%F in ("!LNKBASE!%%N\Windows\System32\config\SOFTWARE") do set "SNAPDATE!NSNAP!=%%~tF"
    )
    if exist "!LNKBASE!%%N" rmdir "!LNKBASE!%%N" >nul 2>&1
)
if exist "!WIN!\CbcLiens\" rmdir "!WIN!\CbcLiens" >nul 2>&1
exit /b 0

:RegSaveCurrent
rem Copie du registre actuel avant de le remplacer
call :NextFolder "!CFG!\CbcAvant" SAVEDIR
if not exist "!SAVEDIR!\" (
    echo   ERREUR : impossible de copier le registre actuel. Rien n'a ete change.
    call :Pause
    exit /b 1
)
robocopy "!CFG!" "!SAVEDIR!" SYSTEM SYSTEM.LOG1 SYSTEM.LOG2 SOFTWARE SOFTWARE.LOG1 SOFTWARE.LOG2 SAM SAM.LOG1 SAM.LOG2 SECURITY SECURITY.LOG1 SECURITY.LOG2 DEFAULT DEFAULT.LOG1 DEFAULT.LOG2 COMPONENTS COMPONENTS.LOG1 COMPONENTS.LOG2 DRIVERS DRIVERS.LOG1 DRIVERS.LOG2 /R:0 /W:0 /NP /NJH /NJS /NDL /NFL >nul 2>&1
if errorlevel 8 (
    echo   ERREUR : la copie du registre actuel a echoue. Rien n'a ete change.
    call :Pause
    exit /b 1
)
if not exist "!SAVEDIR!\SYSTEM" (
    echo   ERREUR : la copie du registre actuel a echoue. Rien n'a ete change.
    call :Pause
    exit /b 1
)
call :Log "Registre actuel copie dans !SAVEDIR!"
echo   Registre actuel copie dans !SAVEDIR!
exit /b 0

:NextFolder
rem Cree le premier dossier libre : base-1, base-2...
set "NF_I=1"
:NextFolderLoop
if exist "%~1-!NF_I!" (
    set /a NF_I+=1
    goto NextFolderLoop
)
set "%~2=%~1-!NF_I!"
mkdir "%~1-!NF_I!" >nul 2>&1
exit /b 0

:Section
>>"!D!" echo.
>>"!D!" echo ==== %~1 ====
exit /b 0

:Pad
set "PD_T=%~1                                        "
set "%~3=!PD_T:~0,%~2!"
exit /b 0

:WarnPower
echo.
echo   ************************************************************************
echo   *  NE PAS ETEINDRE LE PC PENDANT L'OPERATION, meme si cela semble     *
echo   *  bloque : patientez. PC portable : branchez le chargeur.             *
echo   ************************************************************************
echo.
exit /b 0

:Confirm
echo   Pour lancer, tapez OUI puis Entree. Pour annuler, tapez autre chose.
set "REP="
set /p "REP=  Votre reponse : "
if /i "!REP!"=="OUI" exit /b 0
echo   Annule : rien n'a ete modifie.
call :Pause
exit /b 1

:Pause
echo.
set "PZ="
set /p "PZ=  Appuyez sur Entree pour continuer..."
exit /b 0

:Log
if not exist "%OUT%\" exit /b 0
2>nul >>"%JOURNAL%" echo [%date% %time:~0,8%] %~1
exit /b 0
