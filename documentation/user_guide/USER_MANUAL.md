# Manuel Utilisateur - Système de Suivi des Commandes

## Introduction

Ce système automatise le traitement des emails fournisseurs et l'extraction des données des PDF (bons de livraison et factures).

### Fonctionnalités principales

- 📧 **Traitement automatique des emails** : Réception et classification automatique
- 📄 **Extraction PDF** : Extraction intelligente des données des bons de livraison et factures
- 🔍 **Détection d'écarts** : Comparaison commande/livraison/facture
- 💰 **Suivi des paiements** : Gestion des échéances et retards
- 📊 **Rapports** : Vues de contrôle et tableaux de bord

---

## Démarrage Quotidien

### 1. Vérifier que les services sont actifs

#### PostgreSQL

**Windows** :
- Ouvrir "Services" (Win + R → services.msc)
- Vérifier que "postgresql-x64-14" est "Démarré"
- Si non, clic droit → Démarrer

**Linux** :
```bash
sudo systemctl status postgresql
sudo systemctl start postgresql  # Si arrêté
```

**Vérification** :
- Ouvrir pgAdmin
- Se connecter au serveur (localhost:8932)

#### n8n

**Windows** :
```cmd
n8n
```

**Linux** :
```bash
# Si service systemd configuré
sudo systemctl start n8n

# Sinon
n8n
```

**Vérification** :
- Ouvrir http://localhost:5678
- Vous devriez voir l'interface n8n

### 2. Vérifier les workflows actifs

Dans n8n :
1. Aller dans "Executions"
2. Vérifier qu'il n'y a pas d'erreurs récentes
3. Le workflow "01_email_processing" doit être actif (switch ON)

---

## Utilisation Quotidienne

### Consultation des Emails Traités

#### Via pgAdmin

1. Ouvrir pgAdmin
2. Se connecter à `suivi_commande`
3. Ouvrir "Query Tool"
4. Exécuter :

```sql
SELECT
  email_id,
  sender_email,
  subject,
  email_type,
  received_at,
  processed
FROM email_message
WHERE DATE(received_at) = CURRENT_DATE
ORDER BY received_at DESC;
```

#### Via psql (ligne de commande)

```bash
psql -h localhost -p 8932 -U postgres -d suivi_commande
```

```sql
\x  -- Mode étendu pour meilleure lisibilité
SELECT * FROM email_message
WHERE DATE(received_at) = CURRENT_DATE
ORDER BY received_at DESC
LIMIT 5;
```

### Vérification des Pièces Jointes Traitées

```sql
SELECT
  a.attachment_id,
  a.filename,
  a.attachment_type,
  a.processing_status,
  e.sender_email,
  e.subject
FROM email_attachment a
JOIN email_message e ON a.email_id = e.email_id
WHERE DATE(a.created_at) = CURRENT_DATE
ORDER BY a.created_at DESC;
```

### Vérification des Factures en Attente

```sql
SELECT
  invoice_number,
  supplier_name,
  invoice_date,
  total_ttc,
  due_date,
  days_overdue,
  payment_status
FROM v_invoice_payment_status
WHERE payment_status = 'OPEN'
ORDER BY due_date;
```

### Factures en Retard (urgences)

```sql
SELECT
  invoice_number,
  supplier_name,
  total_ttc,
  due_date,
  days_overdue
FROM v_invoice_payment_status
WHERE payment_category = 'OVERDUE'
ORDER BY days_overdue DESC;
```

### Contrôle des Écarts

#### Écarts Commande/Livraison

```sql
SELECT
  order_number,
  delivery_number,
  product_ref,
  ordered_quantity,
  delivered_quantity,
  quantity_gap,
  gap_percentage
FROM v_order_delivery_gaps
ORDER BY ABS(quantity_gap) DESC;
```

#### Écarts Livraison/Facture

```sql
SELECT
  delivery_number,
  invoice_number,
  product_ref,
  delivered_quantity,
  invoiced_quantity,
  quantity_gap,
  gap_percentage
FROM v_delivery_invoice_gaps
WHERE ABS(quantity_gap) > 0
ORDER BY ABS(quantity_gap) DESC;
```

---

## Actions Courantes

### Ajouter un Nouveau Fournisseur

```sql
INSERT INTO supplier (
  name,
  email,
  phone,
  address,
  postal_code,
  city,
  country,
  active
) VALUES (
  'Nom du Fournisseur',
  'contact@fournisseur.fr',
  '01 23 45 67 89',
  '123 Rue Exemple',
  '75001',
  'Paris',
  'France',
  true
);
```

**Ensuite** :
1. Créer un template Python dans `python_scripts/src/templates/`
2. Copier et adapter un template existant
3. Redémarrer n8n

### Ajouter un Nouveau Produit

```sql
INSERT INTO product (
  reference,
  name,
  description,
  unit_of_measure,
  unit_price,
  active
) VALUES (
  'PROD-001',
  'Nom du produit',
  'Description détaillée',
  'UNIT',  -- ou 'KG', 'M', 'L', etc.
  99.99,
  true
);
```

### Marquer une Facture comme Payée

```sql
UPDATE supplier_invoice
SET
  payment_status = 'PAID',
  payment_date = CURRENT_DATE,
  payment_method = 'Virement',
  payment_reference = 'VIR-2024-001'
WHERE invoice_number = 'FAC-2024-XXXX';
```

### Corriger une Quantité Livrée

```sql
UPDATE delivery_note_item
SET quantity = 100  -- Nouvelle quantité
WHERE delivery_item_id = 123;
```

### Retraiter un Email en Erreur

#### Méthode 1 : Via n8n

1. Trouver l'email :
   ```sql
   SELECT email_id, subject, processing_notes
   FROM email_message
   WHERE processed = false;
   ```
2. Dans n8n, aller dans "Executions"
3. Trouver l'exécution échouée
4. Cliquer "Retry"

#### Méthode 2 : Réinitialiser dans la base

```sql
UPDATE email_message
SET
  processed = false,
  processing_notes = NULL
WHERE email_id = 123;
```

Puis relancer le workflow n8n.

### Retraiter un PDF

```sql
UPDATE email_attachment
SET
  processing_status = 'PENDING',
  error_message = NULL
WHERE attachment_id = 456;
```

Puis relancer le workflow approprié.

---

## Rapports

### Rapport Hebdomadaire

```sql
SELECT
  DATE(received_at) as date,
  email_type,
  COUNT(*) as nb_emails
FROM email_message
WHERE received_at >= CURRENT_DATE - INTERVAL '7 days'
GROUP BY DATE(received_at), email_type
ORDER BY date DESC, email_type;
```

### Top 5 Fournisseurs (par volume)

```sql
SELECT
  s.name,
  COUNT(DISTINCT po.po_id) as nb_commandes,
  SUM(po.total_ttc) as total_achats
FROM supplier s
JOIN purchase_order po ON s.supplier_id = po.supplier_id
WHERE po.order_date >= CURRENT_DATE - INTERVAL '30 days'
GROUP BY s.name
ORDER BY total_achats DESC
LIMIT 5;
```

### Statistiques Mensuelles

```sql
SELECT
  DATE_TRUNC('month', order_date) as mois,
  COUNT(*) as nb_commandes,
  SUM(total_ht) as total_ht,
  SUM(total_ttc) as total_ttc
FROM purchase_order
WHERE order_date >= CURRENT_DATE - INTERVAL '12 months'
GROUP BY DATE_TRUNC('month', order_date)
ORDER BY mois DESC;
```

### Taux de Retard de Paiement

```sql
SELECT
  payment_category,
  COUNT(*) as nb_factures,
  SUM(total_ttc) as montant_total
FROM v_invoice_payment_status
GROUP BY payment_category
ORDER BY
  CASE payment_category
    WHEN 'OVERDUE' THEN 1
    WHEN 'DUE_SOON' THEN 2
    WHEN 'OPEN' THEN 3
    WHEN 'PAID' THEN 4
  END;
```

---

## En Cas de Problème

### Email non traité

1. Vérifier dans la base :
   ```sql
   SELECT
     email_id,
     sender_email,
     subject,
     processing_notes
   FROM email_message
   WHERE processed = false
   ORDER BY received_at DESC;
   ```

2. Vérifier les notes de traitement (`processing_notes`)

3. Consulter [TROUBLESHOOTING.md](TROUBLESHOOTING.md)

### PDF non extrait

1. Vérifier le statut :
   ```sql
   SELECT
     attachment_id,
     filename,
     processing_status,
     error_message
   FROM email_attachment
   WHERE processing_status = 'ERROR'
   ORDER BY created_at DESC;
   ```

2. Tester manuellement :
   ```bash
   python python_wrapper/run_bl_extraction.py "chemin/pdf.pdf" 1
   ```

3. Vérifier les logs dans `logs/`

### Workflow n8n bloqué

1. Vérifier les exécutions dans n8n
2. Consulter les logs : Menu → Settings → Logs
3. Redémarrer n8n si nécessaire
4. Vérifier les credentials (Gmail OAuth2, PostgreSQL)

---

## Maintenance

Voir [MAINTENANCE_GUIDE.md](../maintenance/MAINTENANCE_GUIDE.md) pour :
- Sauvegarde quotidienne
- Nettoyage des anciens fichiers
- Mise à jour du système
- Monitoring

---

## Astuces et Bonnes Pratiques

### Optimisation des Requêtes

Toujours ajouter une limite sur les dates :
```sql
-- Bon ✅
SELECT * FROM email_message
WHERE received_at >= CURRENT_DATE - INTERVAL '30 days';

-- Éviter ❌
SELECT * FROM email_message;
```

### Nettoyage Régulier

Archiver les anciennes données (> 2 ans) :
```sql
-- Vérifier d'abord
SELECT COUNT(*)
FROM email_message
WHERE received_at < CURRENT_DATE - INTERVAL '2 years';

-- Puis supprimer (après backup!)
DELETE FROM email_message
WHERE received_at < CURRENT_DATE - INTERVAL '2 years';
```

### Monitoring Quotidien

Requête rapide pour vérifier l'activité :
```sql
SELECT
  'Emails reçus aujourd''hui' as metric,
  COUNT(*) as value
FROM email_message
WHERE DATE(received_at) = CURRENT_DATE

UNION ALL

SELECT
  'PDFs traités aujourd''hui',
  COUNT(*)
FROM email_attachment
WHERE DATE(created_at) = CURRENT_DATE
  AND processing_status = 'COMPLETED';
```

---

## Support

- **Documentation** : Consultez la [FAQ](FAQ.md)
- **Dépannage** : Voir [TROUBLESHOOTING.md](TROUBLESHOOTING.md)
- **Configuration** : Voir [CONFIGURATION.md](CONFIGURATION.md)
