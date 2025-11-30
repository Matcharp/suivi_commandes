-- =============================================================================
-- CRÉATION DU SCHÉMA ET CONFIGURATION DE LA BASE DE DONNÉES
-- =============================================================================
-- Base de données : suivi_commande
-- SGBD : PostgreSQL 14+
-- Description : Configuration initiale de la base de données
-- =============================================================================

-- Configuration du fuseau horaire
SET timezone = 'Europe/Paris';

-- Message de début
DO $$
BEGIN
    RAISE NOTICE '=======================================================';
    RAISE NOTICE 'Configuration de la base de données suivi_commande';
    RAISE NOTICE '=======================================================';
END $$;

-- Utilisation du schéma public (schéma par défaut)
-- Si besoin d'un schéma personnalisé, le créer ici
-- CREATE SCHEMA IF NOT EXISTS suivi_commande;
-- SET search_path TO suivi_commande, public;

-- Pour ce projet, on utilise le schéma public
SET search_path TO public;

-- Extensions PostgreSQL utiles
-- Note : Certaines extensions peuvent nécessiter les droits SUPERUSER

-- Extension pour générer des UUID si nécessaire
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
COMMENT ON EXTENSION "uuid-ossp" IS 'Extension pour générer des UUID';

-- Extension pour fonctions de hachage (utile pour sécurité)
CREATE EXTENSION IF NOT EXISTS "pgcrypto";
COMMENT ON EXTENSION "pgcrypto" IS 'Extension de fonctions cryptographiques';

-- Message de confirmation
DO $$
BEGIN
    RAISE NOTICE 'Configuration terminée avec succès';
    RAISE NOTICE 'Schéma actif : public';
    RAISE NOTICE 'Fuseau horaire : Europe/Paris';
    RAISE NOTICE 'Extensions installées : uuid-ossp, pgcrypto';
END $$;
