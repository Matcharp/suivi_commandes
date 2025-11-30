-- =============================================================================
-- SCRIPT DE ROLLBACK (SUPPRESSION COMPLÈTE)
-- =============================================================================
-- Base de données : suivi_commande
-- SGBD : PostgreSQL 14+
-- Description : Suppression de toutes les tables, vues, fonctions et données
-- ATTENTION : Ce script supprime TOUTES les données de la base !
-- =============================================================================

-- Configuration
SET timezone = 'Europe/Paris';
SET search_path TO public;

-- Message d'avertissement
DO $$
BEGIN
    RAISE NOTICE '=======================================================';
    RAISE NOTICE '⚠️  ATTENTION : SUPPRESSION DE TOUTES LES DONNÉES';
    RAISE NOTICE '=======================================================';
    RAISE NOTICE 'Ce script va supprimer :';
    RAISE NOTICE '  - Toutes les vues';
    RAISE NOTICE '  - Toutes les tables';
    RAISE NOTICE '  - Toutes les fonctions';
    RAISE NOTICE '  - Toutes les données';
    RAISE NOTICE '';
    RAISE NOTICE 'Démarrage du rollback...';
END $$;

-- =============================================================================
-- ÉTAPE 1 : SUPPRESSION DES VUES
-- =============================================================================

DO $$
BEGIN
    RAISE NOTICE '';
    RAISE NOTICE 'Étape 1/4 : Suppression des vues...';
END $$;

DROP VIEW IF EXISTS v_order_summary CASCADE;
DROP VIEW IF EXISTS v_invoice_payment_status CASCADE;
DROP VIEW IF EXISTS v_delivery_invoice_gaps CASCADE;
DROP VIEW IF EXISTS v_order_delivery_gaps CASCADE;

-- =============================================================================
-- ÉTAPE 2 : SUPPRESSION DES TABLES (dans l'ordre des dépendances)
-- =============================================================================

DO $$
BEGIN
    RAISE NOTICE 'Étape 2/4 : Suppression des tables...';
END $$;

-- Suppression des tables de communication
DROP TABLE IF EXISTS email_attachment CASCADE;
DROP TABLE IF EXISTS email_message CASCADE;

-- Suppression des tables transactionnelles (lignes avant en-têtes)
DROP TABLE IF EXISTS supplier_invoice_line CASCADE;
DROP TABLE IF EXISTS supplier_invoice CASCADE;
DROP TABLE IF EXISTS delivery_line CASCADE;
DROP TABLE IF EXISTS delivery_note CASCADE;
DROP TABLE IF EXISTS purchase_order_line CASCADE;
DROP TABLE IF EXISTS purchase_order CASCADE;

-- Suppression des tables de référence
DROP TABLE IF EXISTS product CASCADE;
DROP TABLE IF EXISTS supplier_email CASCADE;
DROP TABLE IF EXISTS customer CASCADE;
DROP TABLE IF EXISTS supplier CASCADE;
DROP TABLE IF EXISTS address CASCADE;

-- =============================================================================
-- ÉTAPE 3 : SUPPRESSION DES FONCTIONS
-- =============================================================================

DO $$
BEGIN
    RAISE NOTICE 'Étape 3/4 : Suppression des fonctions...';
END $$;

DROP FUNCTION IF EXISTS update_updated_at_column() CASCADE;
DROP FUNCTION IF EXISTS update_received_date() CASCADE;

-- =============================================================================
-- ÉTAPE 4 : SUPPRESSION DES EXTENSIONS (optionnel)
-- =============================================================================

-- Note : Les extensions peuvent être partagées par d'autres bases
-- Décommentez ces lignes si vous souhaitez les supprimer également

-- DROP EXTENSION IF EXISTS "uuid-ossp" CASCADE;
-- DROP EXTENSION IF EXISTS "pgcrypto" CASCADE;

-- =============================================================================
-- VÉRIFICATION DE LA SUPPRESSION
-- =============================================================================

DO $$
DECLARE
    table_count INTEGER;
    view_count INTEGER;
    function_count INTEGER;
BEGIN
    RAISE NOTICE 'Étape 4/4 : Vérification...';
    RAISE NOTICE '';

    -- Compte des tables restantes dans le schéma public
    SELECT COUNT(*)
    INTO table_count
    FROM information_schema.tables
    WHERE table_schema = 'public'
      AND table_type = 'BASE TABLE'
      AND table_name IN (
          'address', 'supplier', 'supplier_email', 'customer', 'product',
          'purchase_order', 'purchase_order_line', 'delivery_note', 'delivery_line',
          'supplier_invoice', 'supplier_invoice_line', 'email_message', 'email_attachment'
      );

    -- Compte des vues restantes
    SELECT COUNT(*)
    INTO view_count
    FROM information_schema.views
    WHERE table_schema = 'public'
      AND table_name IN (
          'v_order_delivery_gaps', 'v_delivery_invoice_gaps',
          'v_invoice_payment_status', 'v_order_summary'
      );

    -- Compte des fonctions restantes
    SELECT COUNT(*)
    INTO function_count
    FROM information_schema.routines
    WHERE routine_schema = 'public'
      AND routine_name IN ('update_updated_at_column', 'update_received_date');

    -- Rapport final
    RAISE NOTICE '=======================================================';
    RAISE NOTICE 'RAPPORT DE SUPPRESSION';
    RAISE NOTICE '=======================================================';

    IF table_count = 0 THEN
        RAISE NOTICE '✓ Toutes les tables ont été supprimées';
    ELSE
        RAISE NOTICE '⚠️  Il reste % tables', table_count;
    END IF;

    IF view_count = 0 THEN
        RAISE NOTICE '✓ Toutes les vues ont été supprimées';
    ELSE
        RAISE NOTICE '⚠️  Il reste % vues', view_count;
    END IF;

    IF function_count = 0 THEN
        RAISE NOTICE '✓ Toutes les fonctions ont été supprimées';
    ELSE
        RAISE NOTICE '⚠️  Il reste % fonctions', function_count;
    END IF;

    RAISE NOTICE '';
    RAISE NOTICE '✓ Rollback terminé avec succès';
    RAISE NOTICE '=======================================================';
END $$;

-- =============================================================================
-- LISTE DES OBJETS RESTANTS DANS LE SCHÉMA PUBLIC (pour vérification)
-- =============================================================================

\echo ''
\echo 'TABLES RESTANTES DANS LE SCHÉMA PUBLIC :'
\echo '========================================='

SELECT
    table_name,
    table_type
FROM information_schema.tables
WHERE table_schema = 'public'
  AND table_type = 'BASE TABLE'
ORDER BY table_name;

\echo ''
\echo 'VUES RESTANTES DANS LE SCHÉMA PUBLIC :'
\echo '======================================='

SELECT
    table_name
FROM information_schema.views
WHERE table_schema = 'public'
ORDER BY table_name;

\echo ''
\echo '⚠️  ROLLBACK COMPLET TERMINÉ'
\echo 'Vous pouvez maintenant réexécuter les scripts de création.'
