-- =============================================================================
-- DONNÉES DE TEST COMPLÈTES
-- =============================================================================
-- Base de données : suivi_commande
-- SGBD : PostgreSQL 14+
-- Description : Jeu de données de test complet pour valider le système
-- =============================================================================

-- Configuration
SET timezone = 'Europe/Paris';
SET search_path TO public;

-- Message de début
DO $$
BEGIN
    RAISE NOTICE '=======================================================';
    RAISE NOTICE 'Insertion des données de test';
    RAISE NOTICE '=======================================================';
END $$;

-- =============================================================================
-- NETTOYAGE DES DONNÉES EXISTANTES
-- =============================================================================

DELETE FROM email_attachment;
DELETE FROM email_message;
DELETE FROM supplier_invoice_line;
DELETE FROM supplier_invoice;
DELETE FROM delivery_line;
DELETE FROM delivery_note;
DELETE FROM purchase_order_line;
DELETE FROM purchase_order;
DELETE FROM product;

-- Réinitialisation des séquences
ALTER SEQUENCE product_product_id_seq RESTART WITH 1;
ALTER SEQUENCE purchase_order_po_id_seq RESTART WITH 1;
ALTER SEQUENCE purchase_order_line_po_line_id_seq RESTART WITH 1;
ALTER SEQUENCE delivery_note_delivery_id_seq RESTART WITH 1;
ALTER SEQUENCE delivery_line_delivery_line_id_seq RESTART WITH 1;
ALTER SEQUENCE supplier_invoice_invoice_id_seq RESTART WITH 1;
ALTER SEQUENCE supplier_invoice_line_invoice_line_id_seq RESTART WITH 1;
ALTER SEQUENCE email_message_email_id_seq RESTART WITH 1;
ALTER SEQUENCE email_attachment_attachment_id_seq RESTART WITH 1;

-- =============================================================================
-- INSERTION DES PRODUITS (CATALOGUE)
-- =============================================================================

-- Produits Bruneau
INSERT INTO product (supplier_id, supplier_ref, designation, unit, last_price_ht, active)
VALUES
    (1, 'BRU-RAG-A4-500', 'Ramette papier A4 80g - 500 feuilles', 'pièce', 3.50, TRUE),
    (1, 'BRU-STY-BIC-BLU', 'Stylo Bic Cristal Bleu', 'pièce', 0.30, TRUE),
    (1, 'BRU-ENV-C5-WHT', 'Enveloppe C5 blanche - Boîte de 500', 'boîte', 12.00, TRUE),
    (1, 'BRU-AGR-26MM', 'Agrafeuse 26/6 noir', 'pièce', 5.50, TRUE);

-- Produits Office Depot
INSERT INTO product (supplier_id, supplier_ref, designation, unit, last_price_ht, active)
VALUES
    (2, 'OD-POST-IT-YEL', 'Post-it jaune 76x76mm - Lot de 12', 'lot', 8.90, TRUE),
    (2, 'OD-CLASSEUR-A4', 'Classeur à levier A4 dos 80mm', 'pièce', 2.40, TRUE),
    (2, 'OD-CALC-BASIC', 'Calculatrice de bureau 12 chiffres', 'pièce', 15.00, TRUE);

-- Produits Henry Schein (dentaire)
INSERT INTO product (supplier_id, supplier_ref, designation, unit, last_price_ht, active)
VALUES
    (3, 'HS-GANT-LATEX-M', 'Gants latex non poudrés - Taille M - Boîte 100', 'boîte', 8.50, TRUE),
    (3, 'HS-MASQUE-3P', 'Masques chirurgicaux type II - Boîte 50', 'boîte', 5.20, TRUE),
    (3, 'HS-COMP-STER-5X5', 'Compresses stériles 5x5cm - Sachet de 10', 'sachet', 2.10, TRUE),
    (3, 'HS-ANEST-LIDO-20', 'Anesthésique Lidocaïne 2% - Boîte de 20 cartouches', 'boîte', 18.50, TRUE);

-- Produits GACD
INSERT INTO product (supplier_id, supplier_ref, designation, unit, last_price_ht, active)
VALUES
    (4, 'GACD-FRES-DIAM-140', 'Fraise diamantée ISO 140 - Lot de 5', 'lot', 45.00, TRUE),
    (4, 'GACD-CIM-TEMP', 'Ciment temporaire - Tube 50g', 'tube', 12.80, TRUE),
    (4, 'GACD-COMPO-A2', 'Composite photopolymérisable teinte A2 - 4g', 'seringue', 28.00, TRUE);

-- Produits Sopro
INSERT INTO product (supplier_id, supplier_ref, designation, unit, last_price_ht, active)
VALUES
    (5, 'SOPRO-CAM-INTRA', 'Caméra intra-orale Sopro First', 'pièce', 2500.00, TRUE),
    (5, 'SOPRO-EMBOUT-100', 'Embouts jetables pour caméra - Boîte 100', 'boîte', 35.00, TRUE);

-- =============================================================================
-- SCÉNARIO 1 : COMMANDE COMPLÈTE (BRUNEAU)
-- Commande > Livraison > Facture (cycle complet)
-- =============================================================================

-- Commande PO-2025-BRU-001
INSERT INTO purchase_order (
    supplier_id, customer_id, external_order_ref, order_date,
    estimated_delivery, status, total_ht, total_tva, total_ttc
) VALUES (
    1, 1, 'PO-2025-BRU-001', '2025-01-15',
    '2025-01-20', 'delivered', 150.00, 30.00, 180.00
);

-- Lignes de commande
INSERT INTO purchase_order_line (po_id, line_number, product_id, supplier_ref, description, quantity_ordered, unit_price_ht, vat_rate, total_ht)
VALUES
    (1, 1, 1, 'BRU-RAG-A4-500', 'Ramette papier A4', 20, 3.50, 20.00, 70.00),
    (1, 2, 2, 'BRU-STY-BIC-BLU', 'Stylo Bic bleu', 100, 0.30, 20.00, 30.00),
    (1, 3, 3, 'BRU-ENV-C5-WHT', 'Enveloppe C5', 4, 12.00, 20.00, 48.00);

-- Bon de livraison
INSERT INTO delivery_note (
    supplier_id, customer_id, po_id, delivery_number, delivery_date,
    carrier_name, nb_colis
) VALUES (
    1, 1, 1, 'BL-BRU-20250118-001', '2025-01-18',
    'DPD', 2
);

-- Lignes de livraison (livraison complète)
INSERT INTO delivery_line (delivery_id, po_line_id, product_id, supplier_ref, description, quantity_delivered)
VALUES
    (1, 1, 1, 'BRU-RAG-A4-500', 'Ramette papier A4', 20),
    (1, 2, 2, 'BRU-STY-BIC-BLU', 'Stylo Bic bleu', 100),
    (1, 3, 3, 'BRU-ENV-C5-WHT', 'Enveloppe C5', 4);

-- Facture
INSERT INTO supplier_invoice (
    supplier_id, customer_id, po_id, invoice_number, invoice_date,
    due_date, total_ht, total_tva, total_ttc, payment_status
) VALUES (
    1, 1, 1, 'FAC-BRU-2025-00123', '2025-01-18',
    '2025-02-18', 150.00, 30.00, 180.00, 'PAID'
);

-- Lignes de facture
INSERT INTO supplier_invoice_line (invoice_id, line_number, po_line_id, product_id, supplier_ref, description, quantity_invoiced, unit_price_ht, vat_rate, total_ht)
VALUES
    (1, 1, 1, 1, 'BRU-RAG-A4-500', 'Ramette papier A4', 20, 3.50, 20.00, 70.00),
    (1, 2, 2, 2, 'BRU-STY-BIC-BLU', 'Stylo Bic bleu', 100, 0.30, 20.00, 30.00),
    (1, 3, 3, 3, 'BRU-ENV-C5-WHT', 'Enveloppe C5', 4, 12.00, 20.00, 48.00);

-- Email de confirmation
INSERT INTO email_message (
    message_id, sender_email, sender_name, recipient_email, subject,
    body_text, sent_at, received_at, email_type, supplier_id, po_id, processed
) VALUES (
    'MSG-BRU-001', 'commande@bruneau.fr', 'Service Commandes Bruneau',
    'contact@cabinet-martin.fr', 'Confirmation de commande PO-2025-BRU-001',
    'Nous confirmons votre commande PO-2025-BRU-001 du 15/01/2025. Livraison prévue le 20/01/2025.',
    '2025-01-15 14:30:00+01', '2025-01-15 14:32:00+01', 'ORDER_CONFIRMATION', 1, 1, TRUE
);

-- =============================================================================
-- SCÉNARIO 2 : LIVRAISON PARTIELLE (HENRY SCHEIN)
-- Commande > Livraison partielle (écart à détecter)
-- =============================================================================

-- Commande PO-2025-HS-001
INSERT INTO purchase_order (
    supplier_id, customer_id, external_order_ref, order_date,
    estimated_delivery, status, total_ht, total_tva, total_ttc
) VALUES (
    3, 1, 'PO-2025-HS-001', '2025-01-20',
    '2025-01-25', 'confirmed', 340.00, 68.00, 408.00
);

-- Lignes de commande
INSERT INTO purchase_order_line (po_id, line_number, product_id, supplier_ref, description, quantity_ordered, unit_price_ht, vat_rate, total_ht)
VALUES
    (2, 1, 7, 'HS-GANT-LATEX-M', 'Gants latex M', 20, 8.50, 20.00, 170.00),
    (2, 2, 8, 'HS-MASQUE-3P', 'Masques chirurgicaux', 10, 5.20, 20.00, 52.00),
    (2, 3, 11, 'HS-ANEST-LIDO-20', 'Anesthésique Lidocaïne', 6, 18.50, 20.00, 111.00);

-- Bon de livraison (partiel)
INSERT INTO delivery_note (
    supplier_id, customer_id, po_id, delivery_number, delivery_date,
    carrier_name, nb_colis
) VALUES (
    3, 1, 2, 'BL-HS-20250123-001', '2025-01-23',
    'Chronopost', 1
);

-- Lignes de livraison (livraison partielle : il manque 10 boîtes de gants et 2 boîtes d'anesthésique)
INSERT INTO delivery_line (delivery_id, po_line_id, product_id, supplier_ref, description, quantity_delivered)
VALUES
    (2, 4, 7, 'HS-GANT-LATEX-M', 'Gants latex M', 10),  -- 10/20 livrés (manque 10)
    (2, 5, 8, 'HS-MASQUE-3P', 'Masques chirurgicaux', 10),  -- 10/10 OK
    (2, 6, 11, 'HS-ANEST-LIDO-20', 'Anesthésique Lidocaïne', 4);  -- 4/6 livrés (manque 2)

-- Email de notification de livraison
INSERT INTO email_message (
    message_id, sender_email, sender_name, recipient_email, subject,
    body_text, sent_at, received_at, email_type, supplier_id, delivery_id, processed
) VALUES (
    'MSG-HS-001', 'info@henryschein.fr', 'Henry Schein',
    'contact@cabinet-martin.fr', 'Avis de livraison BL-HS-20250123-001',
    'Votre commande a été expédiée partiellement. Numéro de suivi : CH123456789FR',
    '2025-01-23 10:15:00+01', '2025-01-23 10:17:00+01', 'DELIVERY_NOTIFICATION', 3, 2, TRUE
);

-- =============================================================================
-- SCÉNARIO 3 : FACTURE EN RETARD (OFFICE DEPOT)
-- Commande > Livraison > Facture impayée en retard
-- =============================================================================

-- Commande PO-2025-OD-001
INSERT INTO purchase_order (
    supplier_id, customer_id, external_order_ref, order_date,
    estimated_delivery, status, total_ht, total_tva, total_ttc
) VALUES (
    2, 1, 'PO-2025-OD-001', '2024-12-10',
    '2024-12-15', 'delivered', 200.00, 40.00, 240.00
);

-- Lignes de commande
INSERT INTO purchase_order_line (po_id, line_number, product_id, supplier_ref, description, quantity_ordered, unit_price_ht, vat_rate, total_ht)
VALUES
    (3, 1, 4, 'OD-POST-IT-YEL', 'Post-it jaune', 10, 8.90, 20.00, 89.00),
    (3, 2, 5, 'OD-CLASSEUR-A4', 'Classeur A4', 30, 2.40, 20.00, 72.00),
    (3, 3, 6, 'OD-CALC-BASIC', 'Calculatrice', 2, 15.00, 20.00, 30.00);

-- Bon de livraison
INSERT INTO delivery_note (
    supplier_id, customer_id, po_id, delivery_number, delivery_date,
    carrier_name, nb_colis
) VALUES (
    2, 1, 3, 'BL-OD-20241213-001', '2024-12-13',
    'Colissimo', 1
);

-- Lignes de livraison
INSERT INTO delivery_line (delivery_id, po_line_id, product_id, supplier_ref, description, quantity_delivered)
VALUES
    (3, 7, 4, 'OD-POST-IT-YEL', 'Post-it jaune', 10),
    (3, 8, 5, 'OD-CLASSEUR-A4', 'Classeur A4', 30),
    (3, 9, 6, 'OD-CALC-BASIC', 'Calculatrice', 2);

-- Facture en retard (échéance dépassée)
INSERT INTO supplier_invoice (
    supplier_id, customer_id, po_id, invoice_number, invoice_date,
    due_date, total_ht, total_tva, total_ttc, payment_status
) VALUES (
    2, 1, 3, 'FAC-OD-2024-05678', '2024-12-13',
    '2025-01-13', 200.00, 40.00, 240.00, 'OVERDUE'  -- En retard de 17 jours
);

-- Lignes de facture
INSERT INTO supplier_invoice_line (invoice_id, line_number, po_line_id, product_id, supplier_ref, description, quantity_invoiced, unit_price_ht, vat_rate, total_ht)
VALUES
    (2, 1, 7, 4, 'OD-POST-IT-YEL', 'Post-it jaune', 10, 8.90, 20.00, 89.00),
    (2, 2, 8, 5, 'OD-CLASSEUR-A4', 'Classeur A4', 30, 2.40, 20.00, 72.00),
    (2, 3, 9, 6, 'OD-CALC-BASIC', 'Calculatrice', 2, 15.00, 20.00, 30.00);

-- Email de relance de paiement
INSERT INTO email_message (
    message_id, sender_email, sender_name, recipient_email, subject,
    body_text, sent_at, received_at, email_type, supplier_id, invoice_id, processed
) VALUES (
    'MSG-OD-001', 'comptabilite@officedepot.fr', 'Comptabilité Office Depot',
    'contact@cabinet-martin.fr', 'RELANCE : Facture FAC-OD-2024-05678 en attente de paiement',
    'Nous constatons que votre facture FAC-OD-2024-05678 d''un montant de 240.00 EUR n''a pas été réglée. Merci de régulariser.',
    '2025-01-25 09:00:00+01', '2025-01-25 09:05:00+01', 'PAYMENT_REMINDER', 2, 2, FALSE
);

-- =============================================================================
-- SCÉNARIO 4 : COMMANDE NON LIVRÉE (GACD)
-- Commande confirmée mais pas encore livrée
-- =============================================================================

-- Commande PO-2025-GACD-001
INSERT INTO purchase_order (
    supplier_id, customer_id, external_order_ref, order_date,
    estimated_delivery, status, total_ht, total_tva, total_ttc
) VALUES (
    4, 1, 'PO-2025-GACD-001', '2025-01-22',
    '2025-02-05', 'confirmed', 450.00, 90.00, 540.00
);

-- Lignes de commande
INSERT INTO purchase_order_line (po_id, line_number, product_id, supplier_ref, description, quantity_ordered, unit_price_ht, vat_rate, total_ht)
VALUES
    (4, 1, 12, 'GACD-FRES-DIAM-140', 'Fraise diamantée ISO 140', 5, 45.00, 20.00, 225.00),
    (4, 2, 13, 'GACD-CIM-TEMP', 'Ciment temporaire', 10, 12.80, 20.00, 128.00),
    (4, 3, 14, 'GACD-COMPO-A2', 'Composite A2', 3, 28.00, 20.00, 84.00);

-- Email de confirmation (pas encore de livraison)
INSERT INTO email_message (
    message_id, sender_email, sender_name, recipient_email, subject,
    body_text, sent_at, received_at, email_type, supplier_id, po_id, processed
) VALUES (
    'MSG-GACD-001', 'service@gacd.fr', 'GACD Service Client',
    'contact@cabinet-martin.fr', 'Confirmation de commande PO-2025-GACD-001',
    'Votre commande PO-2025-GACD-001 a bien été enregistrée. Délai de livraison : 2 semaines.',
    '2025-01-22 16:45:00+01', '2025-01-22 16:47:00+01', 'ORDER_CONFIRMATION', 4, 4, TRUE
);

-- =============================================================================
-- SCÉNARIO 5 : MATÉRIEL COÛTEUX (SOPRO)
-- Commande d'équipement avec livraison et facture
-- =============================================================================

-- Commande PO-2025-SOPRO-001
INSERT INTO purchase_order (
    supplier_id, customer_id, external_order_ref, order_date,
    estimated_delivery, status, total_ht, total_tva, total_ttc
) VALUES (
    5, 1, 'PO-2025-SOPRO-001', '2025-01-10',
    '2025-01-17', 'invoiced', 2535.00, 507.00, 3042.00
);

-- Lignes de commande
INSERT INTO purchase_order_line (po_id, line_number, product_id, supplier_ref, description, quantity_ordered, unit_price_ht, vat_rate, total_ht)
VALUES
    (5, 1, 15, 'SOPRO-CAM-INTRA', 'Caméra intra-orale Sopro First', 1, 2500.00, 20.00, 2500.00),
    (5, 2, 16, 'SOPRO-EMBOUT-100', 'Embouts jetables', 1, 35.00, 20.00, 35.00);

-- Bon de livraison
INSERT INTO delivery_note (
    supplier_id, customer_id, po_id, delivery_number, delivery_date,
    carrier_name, nb_colis
) VALUES (
    5, 1, 5, 'BL-SOPRO-20250116-001', '2025-01-16',
    'TNT Express', 1
);

-- Lignes de livraison
INSERT INTO delivery_line (delivery_id, po_line_id, product_id, supplier_ref, description, quantity_delivered)
VALUES
    (4, 13, 15, 'SOPRO-CAM-INTRA', 'Caméra intra-orale', 1),
    (4, 14, 16, 'SOPRO-EMBOUT-100', 'Embouts jetables', 1);

-- Facture
INSERT INTO supplier_invoice (
    supplier_id, customer_id, po_id, invoice_number, invoice_date,
    due_date, total_ht, total_tva, total_ttc, payment_status, payment_date, payment_method
) VALUES (
    5, 1, 5, 'FAC-SOPRO-2025-00012', '2025-01-16',
    '2025-02-16', 2535.00, 507.00, 3042.00, 'PAID', '2025-01-20', 'Virement'
);

-- Lignes de facture
INSERT INTO supplier_invoice_line (invoice_id, line_number, po_line_id, product_id, supplier_ref, description, quantity_invoiced, unit_price_ht, vat_rate, total_ht)
VALUES
    (3, 1, 13, 15, 'SOPRO-CAM-INTRA', 'Caméra intra-orale', 1, 2500.00, 20.00, 2500.00),
    (3, 2, 14, 16, 'SOPRO-EMBOUT-100', 'Embouts jetables', 1, 35.00, 20.00, 35.00);

-- Email de livraison avec pièce jointe (PDF facture)
INSERT INTO email_message (
    message_id, sender_email, sender_name, recipient_email, subject,
    body_text, sent_at, received_at, email_type, supplier_id, invoice_id, processed
) VALUES (
    'MSG-SOPRO-001', 'facturation@sopro.fr', 'Sopro Facturation',
    'contact@cabinet-martin.fr', 'Facture FAC-SOPRO-2025-00012 - Caméra Sopro First',
    'Veuillez trouver ci-joint votre facture FAC-SOPRO-2025-00012 d''un montant de 3042.00 EUR TTC.',
    '2025-01-16 17:30:00+01', '2025-01-16 17:32:00+01', 'INVOICE', 5, 3, TRUE
);

-- Pièce jointe de la facture
INSERT INTO email_attachment (
    email_id, filename, content_type, file_size_kb, storage_path,
    extracted_data, processing_status
) VALUES (
    5, 'FAC-SOPRO-2025-00012.pdf', 'application/pdf', 245,
    '/storage/attachments/2025/01/sopro-invoice-00012.pdf',
    '{"invoice_number": "FAC-SOPRO-2025-00012", "amount": 3042.00, "due_date": "2025-02-16"}',
    'PROCESSED'
);

-- =============================================================================
-- STATISTIQUES FINALES
-- =============================================================================

DO $$
DECLARE
    product_count INTEGER;
    po_count INTEGER;
    delivery_count INTEGER;
    invoice_count INTEGER;
    email_count INTEGER;
BEGIN
    SELECT COUNT(*) INTO product_count FROM product;
    SELECT COUNT(*) INTO po_count FROM purchase_order;
    SELECT COUNT(*) INTO delivery_count FROM delivery_note;
    SELECT COUNT(*) INTO invoice_count FROM supplier_invoice;
    SELECT COUNT(*) INTO email_count FROM email_message;

    RAISE NOTICE '';
    RAISE NOTICE '✓ Données de test insérées avec succès';
    RAISE NOTICE '=======================================================';
    RAISE NOTICE 'STATISTIQUES :';
    RAISE NOTICE '  - % produits', product_count;
    RAISE NOTICE '  - % bons de commande', po_count;
    RAISE NOTICE '  - % bons de livraison', delivery_count;
    RAISE NOTICE '  - % factures', invoice_count;
    RAISE NOTICE '  - % emails', email_count;
    RAISE NOTICE '';
    RAISE NOTICE 'SCÉNARIOS DE TEST :';
    RAISE NOTICE '  1. Commande complète (Bruneau) - Cycle complet OK';
    RAISE NOTICE '  2. Livraison partielle (Henry Schein) - Écarts détectables';
    RAISE NOTICE '  3. Facture en retard (Office Depot) - Paiement overdue';
    RAISE NOTICE '  4. Commande non livrée (GACD) - En attente';
    RAISE NOTICE '  5. Matériel coûteux (Sopro) - Équipement payé';
    RAISE NOTICE '=======================================================';
END $$;

-- Test des vues de contrôle
\echo ''
\echo 'TEST DES VUES DE CONTRÔLE :'
\echo '=============================='
\echo ''
\echo '1. Écarts commandes/livraisons (doit montrer les écarts Henry Schein) :'
SELECT * FROM v_order_delivery_gaps;

\echo ''
\echo '2. Statut des paiements (doit montrer la facture Office Depot en retard) :'
SELECT invoice_number, supplier_name, total_ttc, payment_status, days_overdue, payment_category
FROM v_invoice_payment_status
ORDER BY days_overdue DESC NULLS LAST;

\echo ''
\echo '3. Synthèse des commandes :'
SELECT external_order_ref, supplier_name, order_status, delivery_status, invoice_status, total_ttc
FROM v_order_summary
ORDER BY order_date DESC;
