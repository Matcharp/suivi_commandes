-- =============================================================================
-- DONNÉES DE BASE : FOURNISSEURS
-- =============================================================================
-- Base de données : suivi_commande
-- SGBD : PostgreSQL 14+
-- Description : Insertion des fournisseurs principaux et de leurs emails
-- =============================================================================

-- Configuration
SET timezone = 'Europe/Paris';
SET search_path TO public;

-- Message de début
DO $$
BEGIN
    RAISE NOTICE '=======================================================';
    RAISE NOTICE 'Insertion des données fournisseurs (5 fournisseurs)';
    RAISE NOTICE '=======================================================';
END $$;

-- =============================================================================
-- SUPPRESSION DES DONNÉES EXISTANTES (pour réinitialisation)
-- =============================================================================

-- Suppression des emails fournisseurs existants
DELETE FROM supplier_email;

-- Suppression des fournisseurs existants
DELETE FROM supplier;

-- Réinitialisation des séquences
ALTER SEQUENCE supplier_supplier_id_seq RESTART WITH 1;
ALTER SEQUENCE supplier_email_email_id_seq RESTART WITH 1;

-- =============================================================================
-- INSERTION DES ADRESSES DES FOURNISSEURS
-- =============================================================================

-- Adresse Bruneau
INSERT INTO address (label, line1, line2, postal_code, city, country)
VALUES (
    'Siège Bruneau',
    '185 avenue de Stalingrad',
    NULL,
    '94800',
    'Villejuif',
    'France'
) RETURNING address_id;

-- Adresse Office Depot
INSERT INTO address (label, line1, line2, postal_code, city, country)
VALUES (
    'Siège Office Depot',
    'Parc Ariane - Bâtiment Gémini',
    '2 rue Hélène Boucher',
    '78280',
    'Guyancourt',
    'France'
) RETURNING address_id;

-- Adresse Henry Schein
INSERT INTO address (label, line1, line2, postal_code, city, country)
VALUES (
    'Siège Henry Schein',
    '8 rue Benjamin Franklin',
    NULL,
    '94370',
    'Sucy-en-Brie',
    'France'
) RETURNING address_id;

-- Adresse GACD
INSERT INTO address (label, line1, line2, postal_code, city, country)
VALUES (
    'Siège GACD',
    '9 avenue Édouard Belin',
    NULL,
    '92500',
    'Rueil-Malmaison',
    'France'
) RETURNING address_id;

-- Adresse Sopro
INSERT INTO address (label, line1, line2, postal_code, city, country)
VALUES (
    'Siège Sopro',
    '7 rue de la Porte de Buc',
    NULL,
    '78000',
    'Versailles',
    'France'
) RETURNING address_id;

-- =============================================================================
-- INSERTION DES FOURNISSEURS
-- =============================================================================

-- Fournisseur 1 : Bruneau
INSERT INTO supplier (
    name,
    legal_name,
    siret,
    vat_number,
    email,
    phone,
    billing_address_id,
    shipping_address_id,
    active
) VALUES (
    'Bruneau',
    'Bruneau SAS',
    '12345678901234',
    'FR12345678901',
    'commande@bruneau.fr',
    '+33 1 45 00 00 00',
    1,  -- Référence à l'adresse créée
    1,
    TRUE
);

-- Fournisseur 2 : Office Depot
INSERT INTO supplier (
    name,
    legal_name,
    siret,
    vat_number,
    email,
    phone,
    billing_address_id,
    shipping_address_id,
    active
) VALUES (
    'Office Depot',
    'Office Depot France SAS',
    '23456789012345',
    'FR23456789012',
    'contact@officedepot.fr',
    '+33 1 30 12 00 00',
    2,
    2,
    TRUE
);

-- Fournisseur 3 : Henry Schein
INSERT INTO supplier (
    name,
    legal_name,
    siret,
    vat_number,
    email,
    phone,
    billing_address_id,
    shipping_address_id,
    active
) VALUES (
    'Henry Schein',
    'Henry Schein France SAS',
    '34567890123456',
    'FR34567890123',
    'info@henryschein.fr',
    '+33 1 49 82 00 00',
    3,
    3,
    TRUE
);

-- Fournisseur 4 : GACD
INSERT INTO supplier (
    name,
    legal_name,
    siret,
    vat_number,
    email,
    phone,
    billing_address_id,
    shipping_address_id,
    active
) VALUES (
    'GACD',
    'GACD International SAS',
    '45678901234567',
    'FR45678901234',
    'service@gacd.fr',
    '+33 1 47 51 00 00',
    4,
    4,
    TRUE
);

-- Fournisseur 5 : Sopro
INSERT INTO supplier (
    name,
    legal_name,
    siret,
    vat_number,
    email,
    phone,
    billing_address_id,
    shipping_address_id,
    active
) VALUES (
    'Sopro',
    'Sopro Medical SAS',
    '56789012345678',
    'FR56789012345',
    'commandes@sopro.fr',
    '+33 1 39 50 00 00',
    5,
    5,
    TRUE
);

-- =============================================================================
-- INSERTION DES EMAILS SECONDAIRES DES FOURNISSEURS
-- =============================================================================

-- Emails Bruneau
INSERT INTO supplier_email (supplier_id, email, label, is_primary)
VALUES
    (1, 'commande@bruneau.fr', 'Commandes', TRUE),
    (1, 'facturation@bruneau.fr', 'Facturation', FALSE),
    (1, 'commercial@bruneau.fr', 'Commercial', FALSE);

-- Emails Office Depot
INSERT INTO supplier_email (supplier_id, email, label, is_primary)
VALUES
    (2, 'contact@officedepot.fr', 'Contact général', TRUE),
    (2, 'commandes@officedepot.fr', 'Commandes', FALSE),
    (2, 'comptabilite@officedepot.fr', 'Comptabilité', FALSE);

-- Emails Henry Schein
INSERT INTO supplier_email (supplier_id, email, label, is_primary)
VALUES
    (3, 'info@henryschein.fr', 'Informations', TRUE),
    (3, 'commandes@henryschein.fr', 'Commandes', FALSE),
    (3, 'service-client@henryschein.fr', 'Service client', FALSE);

-- Emails GACD
INSERT INTO supplier_email (supplier_id, email, label, is_primary)
VALUES
    (4, 'service@gacd.fr', 'Service', TRUE),
    (4, 'commandes@gacd.fr', 'Commandes', FALSE),
    (4, 'factures@gacd.fr', 'Factures', FALSE);

-- Emails Sopro
INSERT INTO supplier_email (supplier_id, email, label, is_primary)
VALUES
    (5, 'commandes@sopro.fr', 'Commandes', TRUE),
    (5, 'support@sopro.fr', 'Support technique', FALSE),
    (5, 'facturation@sopro.fr', 'Facturation', FALSE);

-- =============================================================================
-- INSERTION D'UN CLIENT (CABINET DENTAIRE)
-- =============================================================================

-- Adresse du cabinet dentaire
INSERT INTO address (label, line1, line2, postal_code, city, country)
VALUES (
    'Cabinet dentaire',
    '123 rue de la République',
    'Bâtiment A',
    '75001',
    'Paris',
    'France'
) RETURNING address_id;

-- Client : Cabinet dentaire
INSERT INTO customer (
    name,
    vat_number,
    email,
    phone,
    billing_address_id,
    shipping_address_id,
    active
) VALUES (
    'Cabinet Dentaire Dr. Martin',
    'FR98765432109',
    'contact@cabinet-martin.fr',
    '+33 1 42 00 00 00',
    6,  -- Référence à l'adresse du cabinet
    6,
    TRUE
);

-- =============================================================================
-- VÉRIFICATION DES DONNÉES INSÉRÉES
-- =============================================================================

-- Affichage des fournisseurs insérés
DO $$
DECLARE
    supplier_count INTEGER;
    email_count INTEGER;
    customer_count INTEGER;
BEGIN
    SELECT COUNT(*) INTO supplier_count FROM supplier;
    SELECT COUNT(*) INTO email_count FROM supplier_email;
    SELECT COUNT(*) INTO customer_count FROM customer;

    RAISE NOTICE '✓ Données fournisseurs insérées avec succès';
    RAISE NOTICE '  - % fournisseurs créés', supplier_count;
    RAISE NOTICE '  - % emails de fournisseurs créés', email_count;
    RAISE NOTICE '  - % clients créés', customer_count;
    RAISE NOTICE '';
    RAISE NOTICE 'Liste des fournisseurs :';
END $$;

-- Affichage de la liste des fournisseurs
SELECT
    supplier_id,
    name,
    legal_name,
    email,
    phone,
    active
FROM supplier
ORDER BY supplier_id;

-- Affichage de la liste des emails par fournisseur
SELECT
    s.name AS fournisseur,
    se.email,
    se.label,
    se.is_primary
FROM supplier_email se
JOIN supplier s ON se.supplier_id = s.supplier_id
ORDER BY s.name, se.is_primary DESC, se.label;

-- Message de fin
DO $$
BEGIN
    RAISE NOTICE '';
    RAISE NOTICE '✓ Script d''insertion des fournisseurs terminé avec succès';
END $$;
