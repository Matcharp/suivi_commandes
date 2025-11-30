@echo off
REM ====================================================
REM Script pour exécuter tous les tests - Windows
REM ====================================================

echo ====================================================
echo Execution de la Suite de Tests Complete
echo ====================================================
echo.

REM Se placer à la racine du projet
set SCRIPT_DIR=%~dp0
cd /d "%SCRIPT_DIR%\..\.."

REM Afficher l'environnement
echo Environnement:
echo --------------
python --version
psql --version | findstr /C:"psql"
echo.

REM Demander confirmation
set /p CONFIRM="Executer tous les tests ? (O/N): "
if /i not "%CONFIRM%"=="O" (
    echo Tests annules
    exit /b 0
)
echo.

REM ====================================================
REM 1. Vérification des prérequis
REM ====================================================

echo [1/4] Verification des prerequis...
echo ====================================================
python documentation\installation\requirements_check.py
if %ERRORLEVEL% NEQ 0 (
    echo.
    echo ATTENTION: Certains prerequis manquent
    echo Les tests peuvent echouer
    echo.
    pause
)
echo.

REM ====================================================
REM 2. Tests end-to-end
REM ====================================================

echo [2/4] Execution des tests end-to-end...
echo ====================================================
python documentation\testing\test_end_to_end.py
set TEST_RESULT=%ERRORLEVEL%
echo.

REM ====================================================
REM 3. Monitoring
REM ====================================================

echo [3/4] Verification de l'etat du systeme...
echo ====================================================
python documentation\maintenance\monitor.py
echo.

REM ====================================================
REM 4. Backup de test
REM ====================================================

echo [4/4] Test de backup...
echo ====================================================
call documentation\maintenance\backup_database.bat /silent
echo.

REM ====================================================
REM Résumé
REM ====================================================

echo ====================================================
echo RESUME
echo ====================================================
echo.

if %TEST_RESULT% EQU 0 (
    echo [OK] Tous les tests sont passes !
    echo.
    echo Le systeme est pret a etre utilise.
    echo.
    echo Prochaines etapes:
    echo 1. Demarrer n8n: n8n
    echo 2. Ouvrir http://localhost:5678
    echo 3. Importer les workflows depuis n8n_workflows/
    echo 4. Configurer Gmail OAuth2
    echo 5. Activer le workflow principal
) else (
    echo [ATTENTION] Certains tests ont echoue
    echo.
    echo Consultez les erreurs ci-dessus
    echo Documentation:
    echo - documentation\user_guide\TROUBLESHOOTING.md
    echo - documentation\installation\INSTALL_WINDOWS.md
)

echo.
echo ====================================================
pause
