-- =============================================================================
-- CRÉATION DES VUES DE CONTRÔLE
-- =============================================================================
-- Base de données : suivi_commande
-- SGBD : PostgreSQL 14+
-- Description : Vues de contrôle pour suivi des écarts et des paiements
-- =============================================================================

-- Configuration
SET timezone = 'Europe/Paris';
SET search_path TO public;

-- Message de début
DO $$
BEGIN
    RAISE NOTICE '=======================================================';
    RAISE NOTICE 'Création des vues de contrôle (4 vues)';
    RAISE NOTICE '=======================================================';
END $$;

-- =============================================================================
-- VUE 1/4 : v_order_delivery_gaps
-- Description : Écarts entre commandes et livraisons
-- Usage : Identifier les lignes de commande non livrées, partiellement livrées ou sur-livrées
-- =============================================================================

DROP VIEW IF EXISTS v_order_delivery_gaps CASCADE;

CREATE OR REPLACE VIEW v_order_delivery_gaps AS
SELECT
    s.name AS supplier_name,
    po.external_order_ref,
    po.order_date,
    pol.line_number,
    pol.supplier_ref,
    pol.description,
    pol.quantity_ordered,
    COALESCE(SUM(dl.quantity_delivered), 0) AS quantity_delivered,
    pol.quantity_ordered - COALESCE(SUM(dl.quantity_delivered), 0) AS gap_quantity,
    CASE
        WHEN COALESCE(SUM(dl.quantity_delivered), 0) = 0 THEN 'NOT_DELIVERED'
        WHEN COALESCE(SUM(dl.quantity_delivered), 0) < pol.quantity_ordered THEN 'PARTIAL'
        WHEN COALESCE(SUM(dl.quantity_delivered), 0) = pol.quantity_ordered THEN 'DELIVERED'
        ELSE 'OVER_DELIVERED'
    END AS status
FROM purchase_order_line pol
JOIN purchase_order po ON pol.po_id = po.po_id
JOIN supplier s ON po.supplier_id = s.supplier_id
LEFT JOIN delivery_line dl ON pol.po_line_id = dl.po_line_id
GROUP BY
    s.name,
    po.external_order_ref,
    po.order_date,
    pol.line_number,
    pol.supplier_ref,
    pol.description,
    pol.quantity_ordered
HAVING pol.quantity_ordered != COALESCE(SUM(dl.quantity_delivered), 0);

COMMENT ON VIEW v_order_delivery_gaps IS 'Écarts entre quantités commandées et livrées';

-- =============================================================================
-- VUE 2/4 : v_delivery_invoice_gaps
-- Description : Écarts entre livraisons et factures
-- Usage : Identifier les lignes de livraison non facturées, sous-facturées ou sur-facturées
-- =============================================================================

DROP VIEW IF EXISTS v_delivery_invoice_gaps CASCADE;

CREATE OR REPLACE VIEW v_delivery_invoice_gaps AS
SELECT
    s.name AS supplier_name,
    dn.delivery_number,
    dn.delivery_date,
    dl.supplier_ref,
    dl.description,
    dl.quantity_delivered,
    COALESCE(SUM(sil.quantity_invoiced), 0) AS quantity_invoiced,
    dl.quantity_delivered - COALESCE(SUM(sil.quantity_invoiced), 0) AS gap_quantity,
    CASE
        WHEN COALESCE(SUM(sil.quantity_invoiced), 0) = 0 THEN 'NOT_INVOICED'
        WHEN COALESCE(SUM(sil.quantity_invoiced), 0) < dl.quantity_delivered THEN 'UNDER_INVOICED'
        WHEN COALESCE(SUM(sil.quantity_invoiced), 0) = dl.quantity_delivered THEN 'INVOICED'
        ELSE 'OVER_INVOICED'
    END AS status
FROM delivery_line dl
JOIN delivery_note dn ON dl.delivery_id = dn.delivery_id
JOIN supplier s ON dn.supplier_id = s.supplier_id
LEFT JOIN supplier_invoice_line sil ON dl.po_line_id = sil.po_line_id
GROUP BY
    s.name,
    dn.delivery_number,
    dn.delivery_date,
    dl.supplier_ref,
    dl.description,
    dl.quantity_delivered
HAVING dl.quantity_delivered != COALESCE(SUM(sil.quantity_invoiced), 0);

COMMENT ON VIEW v_delivery_invoice_gaps IS 'Écarts entre quantités livrées et facturées';

-- =============================================================================
-- VUE 3/4 : v_invoice_payment_status
-- Description : Statut des paiements avec calcul des retards
-- Usage : Suivi des paiements et identification des factures en retard
-- =============================================================================

DROP VIEW IF EXISTS v_invoice_payment_status CASCADE;

CREATE OR REPLACE VIEW v_invoice_payment_status AS
SELECT
    si.invoice_id,
    si.invoice_number,
    si.invoice_date,
    si.due_date,
    s.name AS supplier_name,
    c.name AS customer_name,
    si.total_ht,
    si.total_tva,
    si.total_ttc,
    si.payment_status,
    si.payment_date,
    si.payment_method,
    CASE
        WHEN si.payment_status = 'PAID' THEN 0
        WHEN si.due_date IS NULL THEN NULL
        ELSE EXTRACT(DAY FROM CURRENT_DATE - si.due_date)::INTEGER
    END AS days_overdue,
    CASE
        WHEN si.payment_status = 'PAID' THEN 'PAID'
        WHEN si.due_date IS NULL THEN 'NO_DUE_DATE'
        WHEN CURRENT_DATE <= si.due_date THEN 'ON_TIME'
        ELSE 'OVERDUE'
    END AS payment_category
FROM supplier_invoice si
JOIN supplier s ON si.supplier_id = s.supplier_id
JOIN customer c ON si.customer_id = c.customer_id;

COMMENT ON VIEW v_invoice_payment_status IS 'Statut des paiements avec calcul des jours de retard';

-- =============================================================================
-- VUE 4/4 : v_order_summary
-- Description : Synthèse complète des commandes
-- Usage : Vue d'ensemble du cycle commande > livraison > facture
-- =============================================================================

DROP VIEW IF EXISTS v_order_summary CASCADE;

CREATE OR REPLACE VIEW v_order_summary AS
SELECT
    po.po_id,
    po.external_order_ref,
    po.order_date,
    po.status AS order_status,
    s.name AS supplier_name,
    c.name AS customer_name,
    po.total_ttc,
    COUNT(DISTINCT dn.delivery_id) AS nb_deliveries,
    COUNT(DISTINCT si.invoice_id) AS nb_invoices,
    CASE
        WHEN COUNT(DISTINCT dn.delivery_id) = 0 THEN 'NOT_DELIVERED'
        WHEN EXISTS (
            SELECT 1
            FROM v_order_delivery_gaps vodg
            WHERE vodg.external_order_ref = po.external_order_ref
        ) THEN 'PARTIAL_DELIVERED'
        ELSE 'FULLY_DELIVERED'
    END AS delivery_status,
    CASE
        WHEN COUNT(DISTINCT si.invoice_id) = 0 THEN 'NOT_INVOICED'
        WHEN EXISTS (
            SELECT 1
            FROM v_delivery_invoice_gaps vdig
            JOIN delivery_note dn2 ON dn2.delivery_number = vdig.delivery_number
            WHERE dn2.po_id = po.po_id
        ) THEN 'PARTIAL_INVOICED'
        ELSE 'FULLY_INVOICED'
    END AS invoice_status
FROM purchase_order po
JOIN supplier s ON po.supplier_id = s.supplier_id
JOIN customer c ON po.customer_id = c.customer_id
LEFT JOIN delivery_note dn ON po.po_id = dn.po_id
LEFT JOIN supplier_invoice si ON po.po_id = si.po_id
GROUP BY
    po.po_id,
    po.external_order_ref,
    po.order_date,
    po.status,
    s.name,
    c.name,
    po.total_ttc;

COMMENT ON VIEW v_order_summary IS 'Synthèse complète des commandes avec statuts de livraison et facturation';

-- =============================================================================
-- PERMISSIONS (optionnel)
-- =============================================================================

-- Si vous avez besoin de donner des permissions spécifiques à un utilisateur
-- Décommentez et adaptez les lignes suivantes :

-- GRANT SELECT ON v_order_delivery_gaps TO votre_utilisateur;
-- GRANT SELECT ON v_delivery_invoice_gaps TO votre_utilisateur;
-- GRANT SELECT ON v_invoice_payment_status TO votre_utilisateur;
-- GRANT SELECT ON v_order_summary TO votre_utilisateur;

-- Message de fin
DO $$
BEGIN
    RAISE NOTICE '✓ Vues de contrôle créées avec succès (4 vues)';
    RAISE NOTICE '  - v_order_delivery_gaps (écarts commandes/livraisons)';
    RAISE NOTICE '  - v_delivery_invoice_gaps (écarts livraisons/factures)';
    RAISE NOTICE '  - v_invoice_payment_status (statut paiements)';
    RAISE NOTICE '  - v_order_summary (synthèse commandes)';
END $$;
