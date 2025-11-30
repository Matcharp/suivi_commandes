-- =============================================================================
-- SCRIPT DE TEST DE CONNEXION À LA BASE DE DONNÉES
-- =============================================================================
-- Base de données : suivi_commande
-- SGBD : PostgreSQL 14+
-- Description : Vérifie la connexion et affiche les informations de version
-- =============================================================================

-- Test de connexion et affichage de la version PostgreSQL
SELECT version() AS postgres_version;

-- Affichage de la base de données courante
SELECT current_database() AS current_database;

-- Affichage de l'utilisateur courant
SELECT current_user AS current_user;

-- Affichage du schéma courant
SELECT current_schema() AS current_schema;

-- Affichage de la date et heure du serveur
SELECT NOW() AS server_datetime;

-- Affichage du fuseau horaire
SELECT current_setting('TIMEZONE') AS timezone;

-- Test simple : création et suppression d'une table de test
DO $$
BEGIN
    -- Création d'une table temporaire
    CREATE TEMP TABLE test_connection (
        id SERIAL PRIMARY KEY,
        test_message TEXT,
        created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
    );

    -- Insertion d'une ligne de test
    INSERT INTO test_connection (test_message)
    VALUES ('Connexion à la base de données réussie !');

    -- Affichage du résultat
    RAISE NOTICE 'Test de connexion : OK';
    RAISE NOTICE 'Table temporaire créée et données insérées avec succès';

    -- La table temporaire sera automatiquement supprimée à la fin de la session
END $$;

-- Message de succès
SELECT '✓ Connexion à la base de données suivi_commande établie avec succès !' AS status;
