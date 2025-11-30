-- =============================================================================
-- CRÉATION DES TABLES TRANSACTIONNELLES
-- =============================================================================
-- Base de données : suivi_commande
-- SGBD : PostgreSQL 14+
-- Description : Tables transactionnelles (commandes, livraisons, factures)
-- =============================================================================

-- Configuration
SET timezone = 'Europe/Paris';
SET search_path TO public;

-- Message de début
DO $$
BEGIN
    RAISE NOTICE '=======================================================';
    RAISE NOTICE 'Création des tables transactionnelles (6 tables)';
    RAISE NOTICE '=======================================================';
END $$;

-- =============================================================================
-- TABLE 1/6 : PURCHASE_ORDER
-- Description : Bons de commande
-- =============================================================================

DROP TABLE IF EXISTS purchase_order CASCADE;

CREATE TABLE purchase_order (
    po_id               BIGSERIAL PRIMARY KEY,
    supplier_id         BIGINT NOT NULL,                     -- FK vers supplier
    customer_id         BIGINT NOT NULL,                     -- FK vers customer
    external_order_ref  TEXT NOT NULL UNIQUE,                -- N° commande fournisseur (unique)
    order_date          DATE NOT NULL,                       -- Date de commande
    estimated_delivery  DATE,                                -- Livraison estimée
    status              TEXT NOT NULL DEFAULT 'confirmed',   -- confirmed, delivered, invoiced
    currency            CHAR(3) DEFAULT 'EUR',               -- Devise (EUR, USD, etc.)
    total_ht            NUMERIC(10,2),                       -- Total HT
    total_tva           NUMERIC(10,2),                       -- Total TVA
    total_ttc           NUMERIC(10,2),                       -- Total TTC
    notes               TEXT,                                -- Notes
    created_at          TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at          TIMESTAMP WITH TIME ZONE DEFAULT NOW(),

    -- Contraintes
    CONSTRAINT fk_po_supplier
        FOREIGN KEY (supplier_id)
        REFERENCES supplier(supplier_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_po_customer
        FOREIGN KEY (customer_id)
        REFERENCES customer(customer_id)
        ON DELETE RESTRICT,

    -- Validation du statut
    CONSTRAINT chk_po_status
        CHECK (status IN ('confirmed', 'delivered', 'invoiced', 'cancelled'))
);

COMMENT ON TABLE purchase_order IS 'Bons de commande (Purchase Orders)';
COMMENT ON COLUMN purchase_order.po_id IS 'Identifiant unique du bon de commande';
COMMENT ON COLUMN purchase_order.external_order_ref IS 'Numéro de commande fournisseur (unique)';
COMMENT ON COLUMN purchase_order.order_date IS 'Date de la commande';
COMMENT ON COLUMN purchase_order.estimated_delivery IS 'Date de livraison estimée';
COMMENT ON COLUMN purchase_order.status IS 'Statut: confirmed, delivered, invoiced, cancelled';
COMMENT ON COLUMN purchase_order.currency IS 'Devise (EUR, USD, etc.)';

-- =============================================================================
-- TABLE 2/6 : PURCHASE_ORDER_LINE
-- Description : Lignes de commande
-- =============================================================================

DROP TABLE IF EXISTS purchase_order_line CASCADE;

CREATE TABLE purchase_order_line (
    po_line_id          BIGSERIAL PRIMARY KEY,
    po_id               BIGINT NOT NULL,                     -- FK vers purchase_order
    line_number         INTEGER NOT NULL,                    -- N° de ligne
    product_id          BIGINT,                              -- FK vers product (optionnel)
    supplier_ref        TEXT,                                -- Référence produit
    description         TEXT,                                -- Description
    quantity_ordered    NUMERIC(10,2) NOT NULL,              -- Quantité commandée
    unit_price_ht       NUMERIC(10,2),                       -- Prix unitaire HT
    vat_rate            NUMERIC(5,2) DEFAULT 20.00,          -- Taux TVA (%)
    total_ht            NUMERIC(10,2),                       -- Total ligne HT
    notes               TEXT,                                -- Notes
    created_at          TIMESTAMP WITH TIME ZONE DEFAULT NOW(),

    -- Contraintes
    CONSTRAINT fk_pol_po
        FOREIGN KEY (po_id)
        REFERENCES purchase_order(po_id)
        ON DELETE CASCADE,

    CONSTRAINT fk_pol_product
        FOREIGN KEY (product_id)
        REFERENCES product(product_id)
        ON DELETE SET NULL,

    -- Un PO ne peut pas avoir deux fois le même numéro de ligne
    CONSTRAINT uq_po_line_number
        UNIQUE (po_id, line_number),

    -- Validation quantité positive
    CONSTRAINT chk_pol_quantity
        CHECK (quantity_ordered > 0)
);

COMMENT ON TABLE purchase_order_line IS 'Lignes de commande';
COMMENT ON COLUMN purchase_order_line.po_line_id IS 'Identifiant unique de la ligne';
COMMENT ON COLUMN purchase_order_line.po_id IS 'Identifiant du bon de commande (FK)';
COMMENT ON COLUMN purchase_order_line.line_number IS 'Numéro de ligne dans la commande';
COMMENT ON COLUMN purchase_order_line.quantity_ordered IS 'Quantité commandée';
COMMENT ON COLUMN purchase_order_line.unit_price_ht IS 'Prix unitaire HT';
COMMENT ON COLUMN purchase_order_line.vat_rate IS 'Taux de TVA en pourcentage';

-- =============================================================================
-- TABLE 3/6 : DELIVERY_NOTE
-- Description : Bons de livraison
-- =============================================================================

DROP TABLE IF EXISTS delivery_note CASCADE;

CREATE TABLE delivery_note (
    delivery_id         BIGSERIAL PRIMARY KEY,
    supplier_id         BIGINT NOT NULL,                     -- FK vers supplier
    customer_id         BIGINT NOT NULL,                     -- FK vers customer
    po_id               BIGINT,                              -- FK vers purchase_order (optionnel)
    delivery_number     TEXT NOT NULL UNIQUE,                -- N° BL fournisseur (unique)
    delivery_date       DATE NOT NULL,                       -- Date livraison
    carrier_name        TEXT,                                -- Nom transporteur
    tour_number         TEXT,                                -- N° tournée
    weight_kg           NUMERIC(10,2),                       -- Poids total (kg)
    volume_dm3          NUMERIC(10,2),                       -- Volume (dm³)
    nb_colis            INTEGER,                             -- Nombre de colis
    comments            TEXT,                                -- Commentaires
    created_at          TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at          TIMESTAMP WITH TIME ZONE DEFAULT NOW(),

    -- Contraintes
    CONSTRAINT fk_delivery_supplier
        FOREIGN KEY (supplier_id)
        REFERENCES supplier(supplier_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_delivery_customer
        FOREIGN KEY (customer_id)
        REFERENCES customer(customer_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_delivery_po
        FOREIGN KEY (po_id)
        REFERENCES purchase_order(po_id)
        ON DELETE SET NULL
);

COMMENT ON TABLE delivery_note IS 'Bons de livraison (Delivery Notes)';
COMMENT ON COLUMN delivery_note.delivery_id IS 'Identifiant unique du bon de livraison';
COMMENT ON COLUMN delivery_note.delivery_number IS 'Numéro de BL fournisseur (unique)';
COMMENT ON COLUMN delivery_note.delivery_date IS 'Date de livraison';
COMMENT ON COLUMN delivery_note.carrier_name IS 'Nom du transporteur';
COMMENT ON COLUMN delivery_note.tour_number IS 'Numéro de tournée';
COMMENT ON COLUMN delivery_note.weight_kg IS 'Poids total en kilogrammes';
COMMENT ON COLUMN delivery_note.volume_dm3 IS 'Volume total en dm³';
COMMENT ON COLUMN delivery_note.nb_colis IS 'Nombre de colis';

-- =============================================================================
-- TABLE 4/6 : DELIVERY_LINE
-- Description : Lignes de livraison
-- =============================================================================

DROP TABLE IF EXISTS delivery_line CASCADE;

CREATE TABLE delivery_line (
    delivery_line_id    BIGSERIAL PRIMARY KEY,
    delivery_id         BIGINT NOT NULL,                     -- FK vers delivery_note
    po_line_id          BIGINT,                              -- FK vers purchase_order_line (optionnel)
    product_id          BIGINT,                              -- FK vers product (optionnel)
    supplier_ref        TEXT,                                -- Référence produit
    description         TEXT,                                -- Description
    quantity_delivered  NUMERIC(10,2) NOT NULL,              -- Quantité livrée
    colis_info          TEXT,                                -- Info sur le colis
    notes               TEXT,                                -- Notes
    created_at          TIMESTAMP WITH TIME ZONE DEFAULT NOW(),

    -- Contraintes
    CONSTRAINT fk_dl_delivery
        FOREIGN KEY (delivery_id)
        REFERENCES delivery_note(delivery_id)
        ON DELETE CASCADE,

    CONSTRAINT fk_dl_po_line
        FOREIGN KEY (po_line_id)
        REFERENCES purchase_order_line(po_line_id)
        ON DELETE SET NULL,

    CONSTRAINT fk_dl_product
        FOREIGN KEY (product_id)
        REFERENCES product(product_id)
        ON DELETE SET NULL,

    -- Validation quantité positive
    CONSTRAINT chk_dl_quantity
        CHECK (quantity_delivered > 0)
);

COMMENT ON TABLE delivery_line IS 'Lignes de livraison';
COMMENT ON COLUMN delivery_line.delivery_line_id IS 'Identifiant unique de la ligne de livraison';
COMMENT ON COLUMN delivery_line.delivery_id IS 'Identifiant du bon de livraison (FK)';
COMMENT ON COLUMN delivery_line.po_line_id IS 'Identifiant de la ligne de commande (FK, optionnel)';
COMMENT ON COLUMN delivery_line.quantity_delivered IS 'Quantité livrée';
COMMENT ON COLUMN delivery_line.colis_info IS 'Informations sur le colis';

-- =============================================================================
-- TABLE 5/6 : SUPPLIER_INVOICE
-- Description : Factures fournisseurs
-- =============================================================================

DROP TABLE IF EXISTS supplier_invoice CASCADE;

CREATE TABLE supplier_invoice (
    invoice_id          BIGSERIAL PRIMARY KEY,
    supplier_id         BIGINT NOT NULL,                     -- FK vers supplier
    customer_id         BIGINT NOT NULL,                     -- FK vers customer
    po_id               BIGINT,                              -- FK vers purchase_order (optionnel)
    invoice_number      TEXT NOT NULL UNIQUE,                -- N° facture (unique)
    invoice_date        DATE NOT NULL,                       -- Date facture
    due_date            DATE,                                -- Date d'échéance
    doc_type            TEXT NOT NULL DEFAULT 'INVOICE',     -- INVOICE, CREDIT_NOTE, PROFORMA
    total_ht            NUMERIC(10,2),                       -- Total HT
    total_discount_ht   NUMERIC(10,2) DEFAULT 0,             -- Remises HT
    shipping_fees_ht    NUMERIC(10,2) DEFAULT 0,             -- Frais de port HT
    total_tva           NUMERIC(10,2),                       -- Total TVA
    total_ttc           NUMERIC(10,2),                       -- Total TTC
    currency            CHAR(3) DEFAULT 'EUR',               -- Devise
    payment_status      TEXT NOT NULL DEFAULT 'OPEN',        -- OPEN, PENDING, PAID, OVERDUE
    payment_method      TEXT,                                -- Virement, Chèque, etc.
    payment_date        DATE,                                -- Date paiement
    external_payment_ref TEXT,                               -- Référence paiement
    notes               TEXT,                                -- Notes
    created_at          TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at          TIMESTAMP WITH TIME ZONE DEFAULT NOW(),

    -- Contraintes
    CONSTRAINT fk_invoice_supplier
        FOREIGN KEY (supplier_id)
        REFERENCES supplier(supplier_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_invoice_customer
        FOREIGN KEY (customer_id)
        REFERENCES customer(customer_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_invoice_po
        FOREIGN KEY (po_id)
        REFERENCES purchase_order(po_id)
        ON DELETE SET NULL,

    -- Validation du type de document
    CONSTRAINT chk_invoice_doc_type
        CHECK (doc_type IN ('INVOICE', 'CREDIT_NOTE', 'PROFORMA')),

    -- Validation du statut de paiement
    CONSTRAINT chk_invoice_payment_status
        CHECK (payment_status IN ('OPEN', 'PENDING', 'PAID', 'OVERDUE', 'CANCELLED'))
);

COMMENT ON TABLE supplier_invoice IS 'Factures fournisseurs';
COMMENT ON COLUMN supplier_invoice.invoice_id IS 'Identifiant unique de la facture';
COMMENT ON COLUMN supplier_invoice.invoice_number IS 'Numéro de facture (unique)';
COMMENT ON COLUMN supplier_invoice.invoice_date IS 'Date de la facture';
COMMENT ON COLUMN supplier_invoice.due_date IS 'Date d''échéance de paiement';
COMMENT ON COLUMN supplier_invoice.doc_type IS 'Type: INVOICE, CREDIT_NOTE, PROFORMA';
COMMENT ON COLUMN supplier_invoice.total_discount_ht IS 'Total des remises HT';
COMMENT ON COLUMN supplier_invoice.shipping_fees_ht IS 'Frais de port HT';
COMMENT ON COLUMN supplier_invoice.payment_status IS 'Statut: OPEN, PENDING, PAID, OVERDUE, CANCELLED';
COMMENT ON COLUMN supplier_invoice.payment_method IS 'Méthode de paiement (Virement, Chèque, etc.)';

-- =============================================================================
-- TABLE 6/6 : SUPPLIER_INVOICE_LINE
-- Description : Lignes de facture
-- =============================================================================

DROP TABLE IF EXISTS supplier_invoice_line CASCADE;

CREATE TABLE supplier_invoice_line (
    invoice_line_id     BIGSERIAL PRIMARY KEY,
    invoice_id          BIGINT NOT NULL,                     -- FK vers supplier_invoice
    line_number         INTEGER NOT NULL,                    -- N° ligne
    po_line_id          BIGINT,                              -- FK vers purchase_order_line (optionnel)
    product_id          BIGINT,                              -- FK vers product (optionnel)
    supplier_ref        TEXT,                                -- Référence produit
    description         TEXT,                                -- Description
    quantity_invoiced   NUMERIC(10,2) NOT NULL,              -- Quantité facturée
    unit_price_ht       NUMERIC(10,2),                       -- Prix unitaire HT
    vat_rate            NUMERIC(5,2) DEFAULT 20.00,          -- Taux TVA (%)
    total_ht            NUMERIC(10,2),                       -- Total ligne HT
    notes               TEXT,                                -- Notes
    created_at          TIMESTAMP WITH TIME ZONE DEFAULT NOW(),

    -- Contraintes
    CONSTRAINT fk_sil_invoice
        FOREIGN KEY (invoice_id)
        REFERENCES supplier_invoice(invoice_id)
        ON DELETE CASCADE,

    CONSTRAINT fk_sil_po_line
        FOREIGN KEY (po_line_id)
        REFERENCES purchase_order_line(po_line_id)
        ON DELETE SET NULL,

    CONSTRAINT fk_sil_product
        FOREIGN KEY (product_id)
        REFERENCES product(product_id)
        ON DELETE SET NULL,

    -- Une facture ne peut pas avoir deux fois le même numéro de ligne
    CONSTRAINT uq_invoice_line_number
        UNIQUE (invoice_id, line_number),

    -- Validation quantité positive
    CONSTRAINT chk_sil_quantity
        CHECK (quantity_invoiced > 0)
);

COMMENT ON TABLE supplier_invoice_line IS 'Lignes de facture';
COMMENT ON COLUMN supplier_invoice_line.invoice_line_id IS 'Identifiant unique de la ligne de facture';
COMMENT ON COLUMN supplier_invoice_line.invoice_id IS 'Identifiant de la facture (FK)';
COMMENT ON COLUMN supplier_invoice_line.line_number IS 'Numéro de ligne dans la facture';
COMMENT ON COLUMN supplier_invoice_line.quantity_invoiced IS 'Quantité facturée';
COMMENT ON COLUMN supplier_invoice_line.unit_price_ht IS 'Prix unitaire HT';
COMMENT ON COLUMN supplier_invoice_line.vat_rate IS 'Taux de TVA en pourcentage';

-- =============================================================================
-- TRIGGERS POUR MISE À JOUR AUTOMATIQUE DE updated_at
-- =============================================================================

-- Trigger pour purchase_order
CREATE TRIGGER trg_purchase_order_updated_at
    BEFORE UPDATE ON purchase_order
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- Trigger pour delivery_note
CREATE TRIGGER trg_delivery_note_updated_at
    BEFORE UPDATE ON delivery_note
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- Trigger pour supplier_invoice
CREATE TRIGGER trg_supplier_invoice_updated_at
    BEFORE UPDATE ON supplier_invoice
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- Message de fin
DO $$
BEGIN
    RAISE NOTICE '✓ Tables transactionnelles créées avec succès (6 tables)';
    RAISE NOTICE '  - purchase_order (bons de commande)';
    RAISE NOTICE '  - purchase_order_line (lignes de commande)';
    RAISE NOTICE '  - delivery_note (bons de livraison)';
    RAISE NOTICE '  - delivery_line (lignes de livraison)';
    RAISE NOTICE '  - supplier_invoice (factures)';
    RAISE NOTICE '  - supplier_invoice_line (lignes de facture)';
    RAISE NOTICE '✓ Triggers de mise à jour automatique créés';
END $$;
