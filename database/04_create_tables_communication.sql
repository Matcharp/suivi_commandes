-- =============================================================================
-- CRÉATION DES TABLES DE COMMUNICATION
-- =============================================================================
-- Base de données : suivi_commande
-- SGBD : PostgreSQL 14+
-- Description : Tables de communication (emails et pièces jointes)
-- =============================================================================

-- Configuration
SET timezone = 'Europe/Paris';
SET search_path TO public;

-- Message de début
DO $$
BEGIN
    RAISE NOTICE '=======================================================';
    RAISE NOTICE 'Création des tables de communication (2 tables)';
    RAISE NOTICE '=======================================================';
END $$;

-- =============================================================================
-- TABLE 1/2 : EMAIL_MESSAGE
-- Description : Emails reçus des fournisseurs
-- =============================================================================

DROP TABLE IF EXISTS email_message CASCADE;

CREATE TABLE email_message (
    email_id            BIGSERIAL PRIMARY KEY,
    message_id          TEXT NOT NULL UNIQUE,                -- Gmail Message ID (unique)
    sender_email        TEXT NOT NULL,                       -- Email expéditeur
    sender_name         TEXT,                                -- Nom expéditeur
    recipient_email     TEXT,                                -- Email destinataire
    subject             TEXT,                                -- Sujet
    body_text           TEXT,                                -- Corps texte
    sent_at             TIMESTAMP WITH TIME ZONE,            -- Date envoi
    received_at         TIMESTAMP WITH TIME ZONE DEFAULT NOW(), -- Date réception
    received_date       DATE,                                -- Date réception (pour index)
    email_type          TEXT,                                -- ORDER_CONFIRMATION, DELIVERY_NOTIFICATION, INVOICE, etc.
    supplier_id         BIGINT,                              -- FK vers supplier (optionnel)
    po_id               BIGINT,                              -- FK vers purchase_order (optionnel)
    delivery_id         BIGINT,                              -- FK vers delivery_note (optionnel)
    invoice_id          BIGINT,                              -- FK vers supplier_invoice (optionnel)
    processed           BOOLEAN DEFAULT FALSE,               -- Traité ou non
    processing_notes    TEXT,                                -- Notes de traitement
    created_at          TIMESTAMP WITH TIME ZONE DEFAULT NOW(),

    -- Contraintes
    CONSTRAINT fk_email_supplier
        FOREIGN KEY (supplier_id)
        REFERENCES supplier(supplier_id)
        ON DELETE SET NULL,

    CONSTRAINT fk_email_po
        FOREIGN KEY (po_id)
        REFERENCES purchase_order(po_id)
        ON DELETE SET NULL,

    CONSTRAINT fk_email_delivery
        FOREIGN KEY (delivery_id)
        REFERENCES delivery_note(delivery_id)
        ON DELETE SET NULL,

    CONSTRAINT fk_email_invoice
        FOREIGN KEY (invoice_id)
        REFERENCES supplier_invoice(invoice_id)
        ON DELETE SET NULL,

    -- Validation du type d'email
    CONSTRAINT chk_email_type
        CHECK (email_type IS NULL OR email_type IN (
            'ORDER_CONFIRMATION',
            'DELIVERY_NOTIFICATION',
            'INVOICE',
            'PAYMENT_REMINDER',
            'GENERAL',
            'OTHER'
        ))
);

COMMENT ON TABLE email_message IS 'Emails reçus des fournisseurs';
COMMENT ON COLUMN email_message.email_id IS 'Identifiant unique de l''email';
COMMENT ON COLUMN email_message.message_id IS 'ID du message (Gmail Message ID, unique)';
COMMENT ON COLUMN email_message.sender_email IS 'Adresse email de l''expéditeur';
COMMENT ON COLUMN email_message.sender_name IS 'Nom de l''expéditeur';
COMMENT ON COLUMN email_message.recipient_email IS 'Adresse email du destinataire';
COMMENT ON COLUMN email_message.subject IS 'Sujet de l''email';
COMMENT ON COLUMN email_message.body_text IS 'Corps du message (texte)';
COMMENT ON COLUMN email_message.sent_at IS 'Date et heure d''envoi';
COMMENT ON COLUMN email_message.received_at IS 'Date et heure de réception';
COMMENT ON COLUMN email_message.received_date IS 'Date de réception (pour indexation)';
COMMENT ON COLUMN email_message.email_type IS 'Type: ORDER_CONFIRMATION, DELIVERY_NOTIFICATION, INVOICE, etc.';
COMMENT ON COLUMN email_message.supplier_id IS 'Fournisseur associé (FK, optionnel)';
COMMENT ON COLUMN email_message.po_id IS 'Bon de commande associé (FK, optionnel)';
COMMENT ON COLUMN email_message.delivery_id IS 'Bon de livraison associé (FK, optionnel)';
COMMENT ON COLUMN email_message.invoice_id IS 'Facture associée (FK, optionnel)';
COMMENT ON COLUMN email_message.processed IS 'Email traité (true) ou non (false)';
COMMENT ON COLUMN email_message.processing_notes IS 'Notes de traitement de l''email';

-- =============================================================================
-- TABLE 2/2 : EMAIL_ATTACHMENT
-- Description : Pièces jointes des emails (PDF principalement)
-- =============================================================================

DROP TABLE IF EXISTS email_attachment CASCADE;

CREATE TABLE email_attachment (
    attachment_id       BIGSERIAL PRIMARY KEY,
    email_id            BIGINT NOT NULL,                     -- FK vers email_message
    filename            TEXT NOT NULL,                       -- Nom fichier
    content_type        TEXT,                                -- Type MIME (application/pdf, etc.)
    file_size_kb        INTEGER,                             -- Taille en Ko
    storage_path        TEXT,                                -- Chemin stockage
    extracted_data      JSONB,                               -- Données extraites (flexible)
    processing_status   TEXT DEFAULT 'PENDING',              -- PENDING, PROCESSED, ERROR
    created_at          TIMESTAMP WITH TIME ZONE DEFAULT NOW(),

    -- Contraintes
    CONSTRAINT fk_attachment_email
        FOREIGN KEY (email_id)
        REFERENCES email_message(email_id)
        ON DELETE CASCADE,

    -- Validation du statut de traitement
    CONSTRAINT chk_attachment_status
        CHECK (processing_status IN ('PENDING', 'PROCESSING', 'PROCESSED', 'ERROR'))
);

COMMENT ON TABLE email_attachment IS 'Pièces jointes des emails (PDF, images, etc.)';
COMMENT ON COLUMN email_attachment.attachment_id IS 'Identifiant unique de la pièce jointe';
COMMENT ON COLUMN email_attachment.email_id IS 'Identifiant de l''email (FK)';
COMMENT ON COLUMN email_attachment.filename IS 'Nom du fichier';
COMMENT ON COLUMN email_attachment.content_type IS 'Type MIME (application/pdf, image/png, etc.)';
COMMENT ON COLUMN email_attachment.file_size_kb IS 'Taille du fichier en kilo-octets';
COMMENT ON COLUMN email_attachment.storage_path IS 'Chemin de stockage du fichier';
COMMENT ON COLUMN email_attachment.extracted_data IS 'Données extraites du fichier (format JSONB)';
COMMENT ON COLUMN email_attachment.processing_status IS 'Statut: PENDING, PROCESSING, PROCESSED, ERROR';

-- =============================================================================
-- TRIGGER POUR MISE À JOUR AUTOMATIQUE DE received_date
-- =============================================================================

-- Fonction pour mettre à jour received_date à partir de received_at
CREATE OR REPLACE FUNCTION update_received_date()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.received_at IS NOT NULL THEN
        NEW.received_date = DATE(NEW.received_at);
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Trigger pour email_message
CREATE TRIGGER trg_email_received_date
    BEFORE INSERT OR UPDATE ON email_message
    FOR EACH ROW
    EXECUTE FUNCTION update_received_date();

-- Message de fin
DO $$
BEGIN
    RAISE NOTICE '✓ Tables de communication créées avec succès (2 tables)';
    RAISE NOTICE '  - email_message (emails reçus)';
    RAISE NOTICE '  - email_attachment (pièces jointes)';
    RAISE NOTICE '✓ Trigger de mise à jour automatique créé';
END $$;
