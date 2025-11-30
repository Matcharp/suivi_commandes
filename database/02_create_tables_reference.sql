-- =============================================================================
-- CRÉATION DES TABLES DE RÉFÉRENCE
-- =============================================================================
-- Base de données : suivi_commande
-- SGBD : PostgreSQL 14+
-- Description : Tables de référence (address, supplier, supplier_email, customer, product)
-- =============================================================================

-- Configuration
SET timezone = 'Europe/Paris';
SET search_path TO public;

-- Message de début
DO $$
BEGIN
    RAISE NOTICE '=======================================================';
    RAISE NOTICE 'Création des tables de référence (5 tables)';
    RAISE NOTICE '=======================================================';
END $$;

-- =============================================================================
-- TABLE 1/5 : ADDRESS
-- Description : Adresses partagées entre fournisseurs et clients
-- =============================================================================

DROP TABLE IF EXISTS address CASCADE;

CREATE TABLE address (
    address_id          BIGSERIAL PRIMARY KEY,
    label               TEXT,                                -- Ex: "Siège social", "Entrepôt"
    line1               TEXT NOT NULL,                       -- Ligne 1 adresse (obligatoire)
    line2               TEXT,                                -- Ligne 2 (optionnel)
    postal_code         TEXT,                                -- Code postal
    city                TEXT,                                -- Ville
    country             TEXT DEFAULT 'France',               -- Pays
    created_at          TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at          TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

COMMENT ON TABLE address IS 'Adresses partagées entre fournisseurs et clients';
COMMENT ON COLUMN address.address_id IS 'Identifiant unique de l''adresse';
COMMENT ON COLUMN address.label IS 'Label de l''adresse (ex: Siège social, Entrepôt)';
COMMENT ON COLUMN address.line1 IS 'Ligne 1 de l''adresse (obligatoire)';
COMMENT ON COLUMN address.line2 IS 'Ligne 2 de l''adresse (complément)';
COMMENT ON COLUMN address.postal_code IS 'Code postal';
COMMENT ON COLUMN address.city IS 'Ville';
COMMENT ON COLUMN address.country IS 'Pays (par défaut: France)';

-- =============================================================================
-- TABLE 2/5 : SUPPLIER
-- Description : Fournisseurs (Bruneau, Office Depot, etc.)
-- =============================================================================

DROP TABLE IF EXISTS supplier CASCADE;

CREATE TABLE supplier (
    supplier_id         BIGSERIAL PRIMARY KEY,
    name                TEXT NOT NULL UNIQUE,                -- Nom commercial (unique)
    legal_name          TEXT,                                -- Raison sociale
    vat_number          TEXT,                                -- N° TVA intracommunautaire
    siret               TEXT,                                -- SIRET (France)
    iban                TEXT,                                -- IBAN pour paiements
    bic                 TEXT,                                -- BIC/SWIFT
    billing_address_id  BIGINT,                              -- FK vers address
    shipping_address_id BIGINT,                              -- FK vers address
    email               TEXT,                                -- Email principal
    phone               TEXT,                                -- Téléphone
    notes               TEXT,                                -- Notes libres
    active              BOOLEAN DEFAULT TRUE,                -- Actif/Inactif
    created_at          TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at          TIMESTAMP WITH TIME ZONE DEFAULT NOW(),

    -- Contraintes de clés étrangères
    CONSTRAINT fk_supplier_billing_address
        FOREIGN KEY (billing_address_id)
        REFERENCES address(address_id)
        ON DELETE SET NULL,

    CONSTRAINT fk_supplier_shipping_address
        FOREIGN KEY (shipping_address_id)
        REFERENCES address(address_id)
        ON DELETE SET NULL
);

COMMENT ON TABLE supplier IS 'Fournisseurs (Bruneau, Office Depot, Henry Schein, etc.)';
COMMENT ON COLUMN supplier.supplier_id IS 'Identifiant unique du fournisseur';
COMMENT ON COLUMN supplier.name IS 'Nom commercial du fournisseur (unique)';
COMMENT ON COLUMN supplier.legal_name IS 'Raison sociale';
COMMENT ON COLUMN supplier.vat_number IS 'Numéro de TVA intracommunautaire';
COMMENT ON COLUMN supplier.siret IS 'Numéro SIRET (France)';
COMMENT ON COLUMN supplier.iban IS 'IBAN pour les paiements';
COMMENT ON COLUMN supplier.bic IS 'Code BIC/SWIFT';
COMMENT ON COLUMN supplier.billing_address_id IS 'Adresse de facturation (FK vers address)';
COMMENT ON COLUMN supplier.shipping_address_id IS 'Adresse de livraison (FK vers address)';
COMMENT ON COLUMN supplier.active IS 'Fournisseur actif (true) ou inactif (false)';

-- =============================================================================
-- TABLE 3/5 : SUPPLIER_EMAIL
-- Description : Emails multiples par fournisseur (commercial, comptabilité, etc.)
-- =============================================================================

DROP TABLE IF EXISTS supplier_email CASCADE;

CREATE TABLE supplier_email (
    email_id            BIGSERIAL PRIMARY KEY,
    supplier_id         BIGINT NOT NULL,                     -- FK vers supplier
    email               TEXT NOT NULL,                       -- Adresse email
    label               TEXT,                                -- Ex: "Commercial", "Facturation"
    is_primary          BOOLEAN DEFAULT FALSE,               -- Email principal
    created_at          TIMESTAMP WITH TIME ZONE DEFAULT NOW(),

    -- Contraintes
    CONSTRAINT fk_supplier_email_supplier
        FOREIGN KEY (supplier_id)
        REFERENCES supplier(supplier_id)
        ON DELETE CASCADE,

    -- Un fournisseur ne peut pas avoir le même email en double
    CONSTRAINT uq_supplier_email
        UNIQUE (supplier_id, email),

    -- Validation format email (basique)
    CONSTRAINT chk_email_format
        CHECK (email ~* '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$')
);

COMMENT ON TABLE supplier_email IS 'Emails multiples par fournisseur';
COMMENT ON COLUMN supplier_email.email_id IS 'Identifiant unique de l''email';
COMMENT ON COLUMN supplier_email.supplier_id IS 'Identifiant du fournisseur (FK)';
COMMENT ON COLUMN supplier_email.email IS 'Adresse email';
COMMENT ON COLUMN supplier_email.label IS 'Label de l''email (ex: Commercial, Facturation)';
COMMENT ON COLUMN supplier_email.is_primary IS 'Email principal (true/false)';

-- =============================================================================
-- TABLE 4/5 : CUSTOMER
-- Description : Clients (votre cabinet dentaire)
-- =============================================================================

DROP TABLE IF EXISTS customer CASCADE;

CREATE TABLE customer (
    customer_id         BIGSERIAL PRIMARY KEY,
    name                TEXT NOT NULL,                       -- Nom du cabinet
    vat_number          TEXT,                                -- N° TVA si assujetti
    external_account_ref TEXT,                               -- Référence comptable externe
    billing_address_id  BIGINT,                              -- FK vers address
    shipping_address_id BIGINT,                              -- FK vers address
    email               TEXT,                                -- Email principal
    phone               TEXT,                                -- Téléphone
    notes               TEXT,                                -- Notes
    active              BOOLEAN DEFAULT TRUE,
    created_at          TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at          TIMESTAMP WITH TIME ZONE DEFAULT NOW(),

    -- Contraintes de clés étrangères
    CONSTRAINT fk_customer_billing_address
        FOREIGN KEY (billing_address_id)
        REFERENCES address(address_id)
        ON DELETE SET NULL,

    CONSTRAINT fk_customer_shipping_address
        FOREIGN KEY (shipping_address_id)
        REFERENCES address(address_id)
        ON DELETE SET NULL
);

COMMENT ON TABLE customer IS 'Clients (cabinet dentaire)';
COMMENT ON COLUMN customer.customer_id IS 'Identifiant unique du client';
COMMENT ON COLUMN customer.name IS 'Nom du client';
COMMENT ON COLUMN customer.vat_number IS 'Numéro de TVA intracommunautaire';
COMMENT ON COLUMN customer.external_account_ref IS 'Référence comptable externe';
COMMENT ON COLUMN customer.billing_address_id IS 'Adresse de facturation (FK vers address)';
COMMENT ON COLUMN customer.shipping_address_id IS 'Adresse de livraison (FK vers address)';
COMMENT ON COLUMN customer.active IS 'Client actif (true) ou inactif (false)';

-- =============================================================================
-- TABLE 5/5 : PRODUCT
-- Description : Catalogue produits par fournisseur
-- =============================================================================

DROP TABLE IF EXISTS product CASCADE;

CREATE TABLE product (
    product_id          BIGSERIAL PRIMARY KEY,
    supplier_id         BIGINT NOT NULL,                     -- FK vers supplier
    supplier_ref        TEXT NOT NULL,                       -- Référence fournisseur
    designation         TEXT NOT NULL,                       -- Désignation produit
    unit                TEXT,                                -- Unité (pièce, boîte, kg)
    last_price_ht       NUMERIC(10,2),                       -- Dernier prix HT constaté
    notes               TEXT,                                -- Notes
    active              BOOLEAN DEFAULT TRUE,
    created_at          TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at          TIMESTAMP WITH TIME ZONE DEFAULT NOW(),

    -- Contraintes
    CONSTRAINT fk_product_supplier
        FOREIGN KEY (supplier_id)
        REFERENCES supplier(supplier_id)
        ON DELETE CASCADE,

    -- Un fournisseur ne peut pas avoir deux fois la même référence
    CONSTRAINT uq_product_supplier_ref
        UNIQUE (supplier_id, supplier_ref)
);

COMMENT ON TABLE product IS 'Catalogue produits par fournisseur';
COMMENT ON COLUMN product.product_id IS 'Identifiant unique du produit';
COMMENT ON COLUMN product.supplier_id IS 'Identifiant du fournisseur (FK)';
COMMENT ON COLUMN product.supplier_ref IS 'Référence produit chez le fournisseur';
COMMENT ON COLUMN product.designation IS 'Désignation du produit';
COMMENT ON COLUMN product.unit IS 'Unité de mesure (pièce, boîte, kg, etc.)';
COMMENT ON COLUMN product.last_price_ht IS 'Dernier prix HT constaté';
COMMENT ON COLUMN product.active IS 'Produit actif (true) ou inactif (false)';

-- =============================================================================
-- TRIGGERS POUR MISE À JOUR AUTOMATIQUE DE updated_at
-- =============================================================================

-- Fonction générique pour mettre à jour updated_at
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Trigger pour address
CREATE TRIGGER trg_address_updated_at
    BEFORE UPDATE ON address
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- Trigger pour supplier
CREATE TRIGGER trg_supplier_updated_at
    BEFORE UPDATE ON supplier
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- Trigger pour customer
CREATE TRIGGER trg_customer_updated_at
    BEFORE UPDATE ON customer
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- Trigger pour product
CREATE TRIGGER trg_product_updated_at
    BEFORE UPDATE ON product
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- Message de fin
DO $$
BEGIN
    RAISE NOTICE '✓ Tables de référence créées avec succès (5 tables)';
    RAISE NOTICE '  - address';
    RAISE NOTICE '  - supplier';
    RAISE NOTICE '  - supplier_email';
    RAISE NOTICE '  - customer';
    RAISE NOTICE '  - product';
    RAISE NOTICE '✓ Triggers de mise à jour automatique créés';
END $$;
