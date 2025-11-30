@echo off
echo ========================================
echo Installation Systeme Suivi Commandes
echo ========================================
echo.

REM Sauvegarde du répertoire actuel
set SCRIPT_DIR=%~dp0
cd /d "%SCRIPT_DIR%\..\.."

REM Vérification des prérequis
echo [1/8] Verification des prerequis...
python documentation\installation\requirements_check.py
if %ERRORLEVEL% NEQ 0 (
    echo.
    echo ERREUR: Prerequis non satisfaits
    echo Installez les composants manquants avant de continuer
    pause
    exit /b 1
)

REM Demander confirmation
echo.
echo ========================================
echo Cette installation va :
echo - Creer la base de donnees PostgreSQL
echo - Executer tous les scripts SQL
echo - Installer les dependances Python
echo ========================================
echo.
set /p CONFIRM="Continuer ? (O/N): "
if /i not "%CONFIRM%"=="O" (
    echo Installation annulee
    exit /b 0
)

REM Installation base de données
echo.
echo [2/8] Creation de la base de donnees PostgreSQL...
set PGPASSWORD=admin
psql -h localhost -p 8932 -U postgres -c "CREATE DATABASE suivi_commande WITH ENCODING 'UTF8';"
if %ERRORLEVEL% NEQ 0 (
    echo ATTENTION: Base deja existante ou erreur - on continue
)

REM Exécution des scripts SQL
echo.
echo [3/8] Execution des scripts SQL...
cd database

echo    - 00_connection_test.sql
psql -h localhost -p 8932 -U postgres -d suivi_commande -f 00_connection_test.sql

echo    - 01_create_schema.sql
psql -h localhost -p 8932 -U postgres -d suivi_commande -f 01_create_schema.sql

echo    - 02_create_tables_reference.sql
psql -h localhost -p 8932 -U postgres -d suivi_commande -f 02_create_tables_reference.sql

echo    - 03_create_tables_transactional.sql
psql -h localhost -p 8932 -U postgres -d suivi_commande -f 03_create_tables_transactional.sql

echo    - 04_create_tables_email.sql
psql -h localhost -p 8932 -U postgres -d suivi_commande -f 04_create_tables_email.sql

echo    - 05_create_views.sql
psql -h localhost -p 8932 -U postgres -d suivi_commande -f 05_create_views.sql

echo    - 06_create_indexes.sql
psql -h localhost -p 8932 -U postgres -d suivi_commande -f 06_create_indexes.sql

cd ..

REM Installation Python
echo.
echo [4/8] Installation des dependances Python...
cd python_scripts
pip install -r requirements.txt
if %ERRORLEVEL% NEQ 0 (
    echo ERREUR: Installation Python echouee
    pause
    exit /b 1
)
cd ..

REM Vérification des dossiers
echo.
echo [5/8] Creation des dossiers necessaires...
if not exist "attachments" mkdir attachments
if not exist "logs" mkdir logs
if not exist "backups" mkdir backups
echo Dossiers crees

REM Test connexion base
echo.
echo [6/8] Test de connexion a la base...
python -c "import psycopg2; conn = psycopg2.connect(host='localhost', port=8932, database='suivi_commande', user='postgres', password='admin'); print('Connexion OK'); conn.close()"
if %ERRORLEVEL% NEQ 0 (
    echo ERREUR: Connexion a la base echouee
    pause
    exit /b 1
)

REM Vérifier que n8n est installé
echo.
echo [7/8] Verification de n8n...
n8n --version >nul 2>&1
if %ERRORLEVEL% NEQ 0 (
    echo.
    echo ATTENTION: n8n n'est pas installe
    echo Installez-le avec: npm install -g n8n
    echo.
    set /p INSTALL_N8N="Installer n8n maintenant ? (O/N): "
    if /i "%INSTALL_N8N%"=="O" (
        npm install -g n8n
    )
)

REM Résumé
echo.
echo [8/8] Installation terminee !
echo.
echo ========================================
echo PROCHAINES ETAPES:
echo ========================================
echo.
echo 1. Demarrer n8n :
echo    n8n
echo.
echo 2. Ouvrir l'interface :
echo    http://localhost:5678
echo.
echo 3. Importer les workflows :
echo    - Aller dans Workflows ^> Import from File
echo    - Importer depuis n8n_workflows/
echo.
echo 4. Configurer Gmail OAuth2 :
echo    - Credentials ^> Add Credential
echo    - Choisir Gmail OAuth2
echo    - Suivre la documentation
echo.
echo 5. Activer le workflow principal :
echo    - 01_email_processing
echo.
echo 6. Consulter la documentation :
echo    - documentation/user_guide/USER_MANUAL.md
echo    - documentation/user_guide/CONFIGURATION.md
echo.
echo ========================================
echo.

pause
