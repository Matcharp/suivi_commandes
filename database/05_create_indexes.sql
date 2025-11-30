-- =============================================================================
-- CRÉATION DES INDEX DE PERFORMANCE
-- =============================================================================
-- Base de données : suivi_commande
-- SGBD : PostgreSQL 14+
-- Description : Index pour optimiser les performances des requêtes
-- =============================================================================

-- Configuration
SET timezone = 'Europe/Paris';
SET search_path TO public;

-- Message de début
DO $$
BEGIN
    RAISE NOTICE '=======================================================';
    RAISE NOTICE 'Création des index de performance';
    RAISE NOTICE '=======================================================';
END $$;

-- =============================================================================
-- INDEX SUR TABLE : SUPPLIER
-- =============================================================================

-- Index sur le nom du fournisseur (recherche fréquente)
CREATE INDEX IF NOT EXISTS idx_supplier_name
    ON supplier(name);

-- Index partiel sur les fournisseurs actifs (filtrage fréquent)
CREATE INDEX IF NOT EXISTS idx_supplier_active
    ON supplier(active)
    WHERE active = TRUE;

COMMENT ON INDEX idx_supplier_name IS 'Index sur le nom du fournisseur';
COMMENT ON INDEX idx_supplier_active IS 'Index partiel sur les fournisseurs actifs';

-- =============================================================================
-- INDEX SUR TABLE : PRODUCT
-- =============================================================================

-- Index sur supplier_id (jointures fréquentes)
CREATE INDEX IF NOT EXISTS idx_product_supplier
    ON product(supplier_id);

-- Index sur supplier_ref (recherche par référence)
CREATE INDEX IF NOT EXISTS idx_product_ref
    ON product(supplier_ref);

-- Index partiel sur les produits actifs
CREATE INDEX IF NOT EXISTS idx_product_active
    ON product(active)
    WHERE active = TRUE;

COMMENT ON INDEX idx_product_supplier IS 'Index sur supplier_id pour jointures';
COMMENT ON INDEX idx_product_ref IS 'Index sur la référence produit fournisseur';
COMMENT ON INDEX idx_product_active IS 'Index partiel sur les produits actifs';

-- =============================================================================
-- INDEX SUR TABLE : PURCHASE_ORDER
-- =============================================================================

-- Index sur external_order_ref (recherche très fréquente)
CREATE INDEX IF NOT EXISTS idx_po_external_ref
    ON purchase_order(external_order_ref);

-- Index sur supplier_id (jointures et filtres)
CREATE INDEX IF NOT EXISTS idx_po_supplier
    ON purchase_order(supplier_id);

-- Index sur customer_id (jointures)
CREATE INDEX IF NOT EXISTS idx_po_customer
    ON purchase_order(customer_id);

-- Index sur order_date (tri et filtres par date)
CREATE INDEX IF NOT EXISTS idx_po_order_date
    ON purchase_order(order_date DESC);

-- Index sur status (filtrage par statut)
CREATE INDEX IF NOT EXISTS idx_po_status
    ON purchase_order(status);

-- Index composite pour requêtes fréquentes (supplier + date)
CREATE INDEX IF NOT EXISTS idx_po_supplier_date
    ON purchase_order(supplier_id, order_date DESC);

COMMENT ON INDEX idx_po_external_ref IS 'Index sur le numéro de commande externe';
COMMENT ON INDEX idx_po_supplier IS 'Index sur le fournisseur';
COMMENT ON INDEX idx_po_customer IS 'Index sur le client';
COMMENT ON INDEX idx_po_order_date IS 'Index sur la date de commande (DESC)';
COMMENT ON INDEX idx_po_status IS 'Index sur le statut de commande';
COMMENT ON INDEX idx_po_supplier_date IS 'Index composite supplier + date';

-- =============================================================================
-- INDEX SUR TABLE : PURCHASE_ORDER_LINE
-- =============================================================================

-- Index sur po_id (jointures avec purchase_order)
CREATE INDEX IF NOT EXISTS idx_pol_po
    ON purchase_order_line(po_id);

-- Index sur product_id (jointures avec product)
CREATE INDEX IF NOT EXISTS idx_pol_product
    ON purchase_order_line(product_id);

-- Index sur supplier_ref (recherche par référence)
CREATE INDEX IF NOT EXISTS idx_pol_supplier_ref
    ON purchase_order_line(supplier_ref);

COMMENT ON INDEX idx_pol_po IS 'Index sur l''ID du bon de commande';
COMMENT ON INDEX idx_pol_product IS 'Index sur l''ID produit';
COMMENT ON INDEX idx_pol_supplier_ref IS 'Index sur la référence fournisseur';

-- =============================================================================
-- INDEX SUR TABLE : DELIVERY_NOTE
-- =============================================================================

-- Index sur delivery_number (recherche très fréquente)
CREATE INDEX IF NOT EXISTS idx_delivery_number
    ON delivery_note(delivery_number);

-- Index sur supplier_id (jointures et filtres)
CREATE INDEX IF NOT EXISTS idx_delivery_supplier
    ON delivery_note(supplier_id);

-- Index sur customer_id (jointures)
CREATE INDEX IF NOT EXISTS idx_delivery_customer
    ON delivery_note(customer_id);

-- Index sur po_id (lien avec commande)
CREATE INDEX IF NOT EXISTS idx_delivery_po
    ON delivery_note(po_id);

-- Index sur delivery_date (tri et filtres par date)
CREATE INDEX IF NOT EXISTS idx_delivery_date
    ON delivery_note(delivery_date DESC);

-- Index composite (supplier + date)
CREATE INDEX IF NOT EXISTS idx_delivery_supplier_date
    ON delivery_note(supplier_id, delivery_date DESC);

COMMENT ON INDEX idx_delivery_number IS 'Index sur le numéro de BL';
COMMENT ON INDEX idx_delivery_supplier IS 'Index sur le fournisseur';
COMMENT ON INDEX idx_delivery_customer IS 'Index sur le client';
COMMENT ON INDEX idx_delivery_po IS 'Index sur le bon de commande associé';
COMMENT ON INDEX idx_delivery_date IS 'Index sur la date de livraison (DESC)';
COMMENT ON INDEX idx_delivery_supplier_date IS 'Index composite supplier + date';

-- =============================================================================
-- INDEX SUR TABLE : DELIVERY_LINE
-- =============================================================================

-- Index sur delivery_id (jointures avec delivery_note)
CREATE INDEX IF NOT EXISTS idx_dl_delivery
    ON delivery_line(delivery_id);

-- Index sur po_line_id (lien avec ligne de commande)
CREATE INDEX IF NOT EXISTS idx_dl_po_line
    ON delivery_line(po_line_id);

-- Index sur product_id (jointures avec product)
CREATE INDEX IF NOT EXISTS idx_dl_product
    ON delivery_line(product_id);

COMMENT ON INDEX idx_dl_delivery IS 'Index sur l''ID du bon de livraison';
COMMENT ON INDEX idx_dl_po_line IS 'Index sur l''ID de la ligne de commande';
COMMENT ON INDEX idx_dl_product IS 'Index sur l''ID produit';

-- =============================================================================
-- INDEX SUR TABLE : SUPPLIER_INVOICE
-- =============================================================================

-- Index sur invoice_number (recherche très fréquente)
CREATE INDEX IF NOT EXISTS idx_invoice_number
    ON supplier_invoice(invoice_number);

-- Index sur supplier_id (jointures et filtres)
CREATE INDEX IF NOT EXISTS idx_invoice_supplier
    ON supplier_invoice(supplier_id);

-- Index sur customer_id (jointures)
CREATE INDEX IF NOT EXISTS idx_invoice_customer
    ON supplier_invoice(customer_id);

-- Index sur po_id (lien avec commande)
CREATE INDEX IF NOT EXISTS idx_invoice_po
    ON supplier_invoice(po_id);

-- Index sur invoice_date (tri et filtres par date)
CREATE INDEX IF NOT EXISTS idx_invoice_date
    ON supplier_invoice(invoice_date DESC);

-- Index sur due_date (suivi des échéances)
CREATE INDEX IF NOT EXISTS idx_invoice_due_date
    ON supplier_invoice(due_date);

-- Index sur payment_status (filtrage par statut de paiement)
CREATE INDEX IF NOT EXISTS idx_invoice_payment_status
    ON supplier_invoice(payment_status);

-- Index partiel sur les factures impayées
CREATE INDEX IF NOT EXISTS idx_invoice_unpaid
    ON supplier_invoice(due_date, total_ttc)
    WHERE payment_status IN ('OPEN', 'PENDING', 'OVERDUE');

-- Index composite (supplier + date)
CREATE INDEX IF NOT EXISTS idx_invoice_supplier_date
    ON supplier_invoice(supplier_id, invoice_date DESC);

COMMENT ON INDEX idx_invoice_number IS 'Index sur le numéro de facture';
COMMENT ON INDEX idx_invoice_supplier IS 'Index sur le fournisseur';
COMMENT ON INDEX idx_invoice_customer IS 'Index sur le client';
COMMENT ON INDEX idx_invoice_po IS 'Index sur le bon de commande associé';
COMMENT ON INDEX idx_invoice_date IS 'Index sur la date de facture (DESC)';
COMMENT ON INDEX idx_invoice_due_date IS 'Index sur la date d''échéance';
COMMENT ON INDEX idx_invoice_payment_status IS 'Index sur le statut de paiement';
COMMENT ON INDEX idx_invoice_unpaid IS 'Index partiel sur les factures impayées';
COMMENT ON INDEX idx_invoice_supplier_date IS 'Index composite supplier + date';

-- =============================================================================
-- INDEX SUR TABLE : SUPPLIER_INVOICE_LINE
-- =============================================================================

-- Index sur invoice_id (jointures avec supplier_invoice)
CREATE INDEX IF NOT EXISTS idx_sil_invoice
    ON supplier_invoice_line(invoice_id);

-- Index sur po_line_id (lien avec ligne de commande)
CREATE INDEX IF NOT EXISTS idx_sil_po_line
    ON supplier_invoice_line(po_line_id);

-- Index sur product_id (jointures avec product)
CREATE INDEX IF NOT EXISTS idx_sil_product
    ON supplier_invoice_line(product_id);

COMMENT ON INDEX idx_sil_invoice IS 'Index sur l''ID de la facture';
COMMENT ON INDEX idx_sil_po_line IS 'Index sur l''ID de la ligne de commande';
COMMENT ON INDEX idx_sil_product IS 'Index sur l''ID produit';

-- =============================================================================
-- INDEX SUR TABLE : EMAIL_MESSAGE
-- =============================================================================

-- Index unique sur message_id (recherche par ID Gmail)
CREATE INDEX IF NOT EXISTS idx_email_message_id
    ON email_message(message_id);

-- Index sur sender_email (filtrage par expéditeur)
CREATE INDEX IF NOT EXISTS idx_email_sender
    ON email_message(sender_email);

-- Index sur email_type (filtrage par type)
CREATE INDEX IF NOT EXISTS idx_email_type
    ON email_message(email_type);

-- Index sur received_at (tri chronologique)
CREATE INDEX IF NOT EXISTS idx_email_received
    ON email_message(received_at DESC);

-- Index sur received_date (filtrage par date)
CREATE INDEX IF NOT EXISTS idx_email_received_date
    ON email_message(received_date DESC);

-- Index partiel sur les emails non traités
CREATE INDEX IF NOT EXISTS idx_email_unprocessed
    ON email_message(received_at DESC)
    WHERE processed = FALSE;

-- Index sur supplier_id (lien avec fournisseur)
CREATE INDEX IF NOT EXISTS idx_email_supplier
    ON email_message(supplier_id);

-- Index sur po_id (lien avec commande)
CREATE INDEX IF NOT EXISTS idx_email_po
    ON email_message(po_id);

-- Index sur delivery_id (lien avec livraison)
CREATE INDEX IF NOT EXISTS idx_email_delivery
    ON email_message(delivery_id);

-- Index sur invoice_id (lien avec facture)
CREATE INDEX IF NOT EXISTS idx_email_invoice
    ON email_message(invoice_id);

COMMENT ON INDEX idx_email_message_id IS 'Index sur le message ID (Gmail)';
COMMENT ON INDEX idx_email_sender IS 'Index sur l''email expéditeur';
COMMENT ON INDEX idx_email_type IS 'Index sur le type d''email';
COMMENT ON INDEX idx_email_received IS 'Index sur la date de réception (DESC)';
COMMENT ON INDEX idx_email_received_date IS 'Index sur la date de réception (DATE)';
COMMENT ON INDEX idx_email_unprocessed IS 'Index partiel sur les emails non traités';
COMMENT ON INDEX idx_email_supplier IS 'Index sur le fournisseur associé';
COMMENT ON INDEX idx_email_po IS 'Index sur le bon de commande associé';
COMMENT ON INDEX idx_email_delivery IS 'Index sur le bon de livraison associé';
COMMENT ON INDEX idx_email_invoice IS 'Index sur la facture associée';

-- =============================================================================
-- INDEX SUR TABLE : EMAIL_ATTACHMENT
-- =============================================================================

-- Index sur email_id (jointures avec email_message)
CREATE INDEX IF NOT EXISTS idx_attachment_email
    ON email_attachment(email_id);

-- Index sur processing_status (filtrage par statut)
CREATE INDEX IF NOT EXISTS idx_attachment_status
    ON email_attachment(processing_status);

-- Index partiel sur les pièces jointes en attente
CREATE INDEX IF NOT EXISTS idx_attachment_pending
    ON email_attachment(created_at)
    WHERE processing_status = 'PENDING';

-- Index GIN sur extracted_data (recherche dans JSONB)
CREATE INDEX IF NOT EXISTS idx_attachment_extracted_data
    ON email_attachment USING GIN (extracted_data);

COMMENT ON INDEX idx_attachment_email IS 'Index sur l''ID email';
COMMENT ON INDEX idx_attachment_status IS 'Index sur le statut de traitement';
COMMENT ON INDEX idx_attachment_pending IS 'Index partiel sur les pièces jointes en attente';
COMMENT ON INDEX idx_attachment_extracted_data IS 'Index GIN sur les données extraites (JSONB)';

-- =============================================================================
-- ANALYSE DES TABLES POUR MISE À JOUR DES STATISTIQUES
-- =============================================================================

ANALYZE address;
ANALYZE supplier;
ANALYZE supplier_email;
ANALYZE customer;
ANALYZE product;
ANALYZE purchase_order;
ANALYZE purchase_order_line;
ANALYZE delivery_note;
ANALYZE delivery_line;
ANALYZE supplier_invoice;
ANALYZE supplier_invoice_line;
ANALYZE email_message;
ANALYZE email_attachment;

-- Message de fin
DO $$
BEGIN
    RAISE NOTICE '✓ Index de performance créés avec succès';
    RAISE NOTICE '  - supplier: 2 index';
    RAISE NOTICE '  - product: 3 index';
    RAISE NOTICE '  - purchase_order: 6 index';
    RAISE NOTICE '  - purchase_order_line: 3 index';
    RAISE NOTICE '  - delivery_note: 6 index';
    RAISE NOTICE '  - delivery_line: 3 index';
    RAISE NOTICE '  - supplier_invoice: 9 index';
    RAISE NOTICE '  - supplier_invoice_line: 3 index';
    RAISE NOTICE '  - email_message: 10 index';
    RAISE NOTICE '  - email_attachment: 4 index';
    RAISE NOTICE '✓ Statistiques des tables mises à jour (ANALYZE)';
END $$;
