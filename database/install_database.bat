@echo off
REM =============================================================================
REM SCRIPT D'INSTALLATION AUTOMATIQUE DE LA BASE DE DONNÉES
REM =============================================================================
REM Base de données : suivi_commande
REM SGBD : PostgreSQL 14+
REM Description : Installation automatique de toutes les tables, vues et données
REM =============================================================================

chcp 65001 > nul
cls

echo.
echo ========================================================================
echo   INSTALLATION DE LA BASE DE DONNÉES - SUIVI COMMANDES FOURNISSEURS
echo ========================================================================
echo.
echo   Base de données : suivi_commande
echo   Host            : localhost
echo   Port            : 8932
echo   User            : postgres
echo.
echo ========================================================================
echo.

REM =============================================================================
REM CONFIGURATION
REM =============================================================================

set PGHOST=localhost
set PGPORT=8932
set PGDATABASE=suivi_commande
set PGUSER=postgres
set PGPASSWORD=admin

REM Chemin vers psql (à adapter si nécessaire)
set PSQL=psql

REM =============================================================================
REM VÉRIFICATION DE PSQL
REM =============================================================================

echo [ÉTAPE 0/9] Vérification de PostgreSQL...
echo.

%PSQL% --version > nul 2>&1
if %ERRORLEVEL% NEQ 0 (
    echo [ERREUR] psql n'est pas disponible !
    echo.
    echo Veuillez vérifier que PostgreSQL est installé et que psql est dans le PATH.
    echo Ou modifiez la variable PSQL dans ce script pour pointer vers psql.exe
    echo.
    echo Exemple : set PSQL="C:\Program Files\PostgreSQL\14\bin\psql.exe"
    echo.
    pause
    exit /b 1
)

echo [OK] PostgreSQL trouvé
echo.

REM =============================================================================
REM TEST DE CONNEXION
REM =============================================================================

echo [ÉTAPE 1/9] Test de connexion à la base de données...
echo.

%PSQL% -h %PGHOST% -p %PGPORT% -U %PGUSER% -d %PGDATABASE% -c "SELECT version();" > nul 2>&1
if %ERRORLEVEL% NEQ 0 (
    echo [ERREUR] Impossible de se connecter à la base de données !
    echo.
    echo Vérifiez que :
    echo   - PostgreSQL est démarré sur le port %PGPORT%
    echo   - La base de données '%PGDATABASE%' existe
    echo   - L'utilisateur '%PGUSER%' a les droits nécessaires
    echo   - Le mot de passe est correct : %PGPASSWORD%
    echo.
    pause
    exit /b 1
)

echo [OK] Connexion réussie
echo.

REM =============================================================================
REM CONFIRMATION DE L'UTILISATEUR
REM =============================================================================

echo.
echo ⚠️  ATTENTION ⚠️
echo.
echo Ce script va :
echo   - Créer/recréer toutes les tables
echo   - Créer toutes les vues
echo   - Insérer les données de test
echo.
echo Si des données existent déjà, elles seront ÉCRASÉES !
echo.
set /p CONFIRM="Voulez-vous continuer ? (O/N) : "

if /i not "%CONFIRM%"=="O" (
    echo.
    echo Installation annulée.
    echo.
    pause
    exit /b 0
)

echo.
echo ========================================================================
echo   DÉBUT DE L'INSTALLATION
echo ========================================================================
echo.

REM =============================================================================
REM EXÉCUTION DES SCRIPTS SQL
REM =============================================================================

REM Script 1 : Configuration du schéma
echo [ÉTAPE 2/9] Configuration du schéma et extensions...
%PSQL% -h %PGHOST% -p %PGPORT% -U %PGUSER% -d %PGDATABASE% -f 01_create_schema.sql > nul
if %ERRORLEVEL% NEQ 0 (
    echo [ERREUR] Échec de la configuration du schéma
    pause
    exit /b 1
)
echo [OK] Schéma configuré
echo.

REM Script 2 : Tables de référence
echo [ÉTAPE 3/9] Création des tables de référence (5 tables)...
%PSQL% -h %PGHOST% -p %PGPORT% -U %PGUSER% -d %PGDATABASE% -f 02_create_tables_reference.sql > nul
if %ERRORLEVEL% NEQ 0 (
    echo [ERREUR] Échec de la création des tables de référence
    pause
    exit /b 1
)
echo [OK] Tables de référence créées
echo.

REM Script 3 : Tables transactionnelles
echo [ÉTAPE 4/9] Création des tables transactionnelles (6 tables)...
%PSQL% -h %PGHOST% -p %PGPORT% -U %PGUSER% -d %PGDATABASE% -f 03_create_tables_transactions.sql > nul
if %ERRORLEVEL% NEQ 0 (
    echo [ERREUR] Échec de la création des tables transactionnelles
    pause
    exit /b 1
)
echo [OK] Tables transactionnelles créées
echo.

REM Script 4 : Tables de communication
echo [ÉTAPE 5/9] Création des tables de communication (2 tables)...
%PSQL% -h %PGHOST% -p %PGPORT% -U %PGUSER% -d %PGDATABASE% -f 04_create_tables_communication.sql > nul
if %ERRORLEVEL% NEQ 0 (
    echo [ERREUR] Échec de la création des tables de communication
    pause
    exit /b 1
)
echo [OK] Tables de communication créées
echo.

REM Script 5 : Index de performance
echo [ÉTAPE 6/9] Création des index de performance...
%PSQL% -h %PGHOST% -p %PGPORT% -U %PGUSER% -d %PGDATABASE% -f 05_create_indexes.sql > nul
if %ERRORLEVEL% NEQ 0 (
    echo [ERREUR] Échec de la création des index
    pause
    exit /b 1
)
echo [OK] Index créés
echo.

REM Script 6 : Vues de contrôle
echo [ÉTAPE 7/9] Création des vues de contrôle (4 vues)...
%PSQL% -h %PGHOST% -p %PGPORT% -U %PGUSER% -d %PGDATABASE% -f 06_create_views.sql > nul
if %ERRORLEVEL% NEQ 0 (
    echo [ERREUR] Échec de la création des vues
    pause
    exit /b 1
)
echo [OK] Vues créées
echo.

REM Script 7 : Données fournisseurs
echo [ÉTAPE 8/9] Insertion des données fournisseurs (5 fournisseurs)...
%PSQL% -h %PGHOST% -p %PGPORT% -U %PGUSER% -d %PGDATABASE% -f 07_seed_suppliers.sql > nul
if %ERRORLEVEL% NEQ 0 (
    echo [ERREUR] Échec de l'insertion des fournisseurs
    pause
    exit /b 1
)
echo [OK] Fournisseurs insérés
echo.

REM Script 8 : Données de test
echo [ÉTAPE 9/9] Insertion des données de test (5 scénarios)...
%PSQL% -h %PGHOST% -p %PGPORT% -U %PGUSER% -d %PGDATABASE% -f 08_seed_test_data.sql > nul
if %ERRORLEVEL% NEQ 0 (
    echo [ERREUR] Échec de l'insertion des données de test
    pause
    exit /b 1
)
echo [OK] Données de test insérées
echo.

REM =============================================================================
REM VÉRIFICATION FINALE
REM =============================================================================

echo.
echo ========================================================================
echo   VÉRIFICATION DE L'INSTALLATION
echo ========================================================================
echo.

echo Comptage des objets créés...
echo.

REM Compter les tables
for /f %%i in ('%PSQL% -h %PGHOST% -p %PGPORT% -U %PGUSER% -d %PGDATABASE% -t -c "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='public' AND table_type='BASE TABLE';"') do set TABLE_COUNT=%%i

REM Compter les vues
for /f %%i in ('%PSQL% -h %PGHOST% -p %PGPORT% -U %PGUSER% -d %PGDATABASE% -t -c "SELECT COUNT(*) FROM information_schema.views WHERE table_schema='public';"') do set VIEW_COUNT=%%i

REM Compter les fournisseurs
for /f %%i in ('%PSQL% -h %PGHOST% -p %PGPORT% -U %PGUSER% -d %PGDATABASE% -t -c "SELECT COUNT(*) FROM supplier;"') do set SUPPLIER_COUNT=%%i

REM Compter les commandes
for /f %%i in ('%PSQL% -h %PGHOST% -p %PGPORT% -U %PGUSER% -d %PGDATABASE% -t -c "SELECT COUNT(*) FROM purchase_order;"') do set PO_COUNT=%%i

echo [RÉSULTAT]
echo   - Tables créées       : %TABLE_COUNT% (attendu : 13)
echo   - Vues créées         : %VIEW_COUNT% (attendu : 4)
echo   - Fournisseurs        : %SUPPLIER_COUNT% (attendu : 5)
echo   - Commandes de test   : %PO_COUNT% (attendu : 5)
echo.

REM =============================================================================
REM SUCCÈS
REM =============================================================================

echo.
echo ========================================================================
echo   ✓ INSTALLATION TERMINÉE AVEC SUCCÈS !
echo ========================================================================
echo.
echo La base de données est prête à être utilisée.
echo.
echo Prochaines étapes :
echo   1. Vérifier les vues de contrôle dans pgAdmin ou via psql
echo   2. Configurer n8n pour se connecter à la base
echo   3. Tester les workflows de suivi des commandes
echo.
echo Pour réinitialiser la base : exécutez 99_rollback.sql
echo.
echo ========================================================================
echo.

pause
