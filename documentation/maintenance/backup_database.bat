@echo off
REM ===========================================
REM Script de Sauvegarde PostgreSQL - Windows
REM ===========================================

setlocal

REM Configuration
set PGHOST=localhost
set PGPORT=8932
set PGDATABASE=suivi_commande
set PGUSER=postgres
set PGPASSWORD=admin

REM Dossier de backup (ajuster selon votre installation)
set SCRIPT_DIR=%~dp0
set PROJECT_DIR=%SCRIPT_DIR%..\..
set BACKUP_DIR=%PROJECT_DIR%\backups

REM Nom du fichier avec date et heure
for /f "tokens=2-4 delims=/ " %%a in ('date /t') do (set mydate=%%c%%a%%b)
for /f "tokens=1-2 delims=: " %%a in ('time /t') do (set mytime=%%a%%b)
set BACKUP_FILE=%BACKUP_DIR%\backup_%mydate%_%mytime: =0%.dump

REM Créer le dossier si nécessaire
if not exist "%BACKUP_DIR%" (
    echo Creation du dossier de backup : %BACKUP_DIR%
    mkdir "%BACKUP_DIR%"
)

REM Affichage
echo ========================================
echo Sauvegarde de la base suivi_commande
echo ========================================
echo Date : %DATE% %TIME%
echo Fichier : %BACKUP_FILE%
echo ========================================
echo.

REM Backup
echo [1/3] Execution de pg_dump...
pg_dump -h %PGHOST% -p %PGPORT% -U %PGUSER% -d %PGDATABASE% -F c -f "%BACKUP_FILE%"

if %ERRORLEVEL% EQU 0 (
    echo [OK] Sauvegarde reussie !
    echo.

    REM Afficher la taille
    for %%A in ("%BACKUP_FILE%") do (
        echo Taille : %%~zA octets
    )
    echo.

    REM Nettoyage (garder 30 jours)
    echo [2/3] Nettoyage des anciens backups (^> 30 jours)...
    forfiles /p "%BACKUP_DIR%" /m *.dump /d -30 /c "cmd /c echo Suppression : @file && del @path" 2>nul
    if %ERRORLEVEL% NEQ 0 (
        echo Aucun ancien backup a supprimer
    )
    echo.

    REM Vérification de l'intégrité
    echo [3/3] Verification de l'integrite...
    pg_restore -l "%BACKUP_FILE%" >nul 2>&1
    if %ERRORLEVEL% EQU 0 (
        echo [OK] Backup integre et valide
    ) else (
        echo [ERREUR] Backup potentiellement corrompu !
    )
    echo.

    echo ========================================
    echo Sauvegarde terminee avec succes
    echo ========================================
) else (
    echo.
    echo ========================================
    echo [ERREUR] La sauvegarde a echoue !
    echo ========================================
    echo.
    echo Verifications :
    echo - PostgreSQL est-il demarre ?
    echo - Le port 8932 est-il correct ?
    echo - Le mot de passe est-il correct ?
    echo - L'espace disque est-il suffisant ?
    echo.
)

REM Nettoyer les variables d'environnement
endlocal

REM Pause si exécuté directement (pas via planificateur)
echo.
if /i "%1" NEQ "/silent" pause
