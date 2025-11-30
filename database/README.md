# Base de Données - Système de Suivi des Commandes Fournisseurs

## 📋 Vue d'ensemble

Ce répertoire contient tous les scripts SQL nécessaires pour créer et initialiser la base de données PostgreSQL du système de suivi automatisé des commandes fournisseurs.

**Projet** : Système de Suivi Automatisé des Commandes Fournisseurs
**Client** : Cabinet dentaire
**SGBD** : PostgreSQL 14+
**Base de données** : `suivi_commande`

---

## 🗄️ Configuration de la Base de Données

### Paramètres de Connexion

```
Host:     localhost
Port:     8932
Database: suivi_commande
User:     postgres
Password: admin
```

---

## 📁 Structure des Fichiers

| Fichier | Description | Ordre |
|---------|-------------|-------|
| `00_connection_test.sql` | Test de connexion à la base | - |
| `01_create_schema.sql` | Configuration du schéma et extensions | 1 |
| `02_create_tables_reference.sql` | Tables de référence (5 tables) | 2 |
| `03_create_tables_transactions.sql` | Tables transactionnelles (6 tables) | 3 |
| `04_create_tables_communication.sql` | Tables de communication (2 tables) | 4 |
| `05_create_indexes.sql` | Index de performance | 5 |
| `06_create_views.sql` | Vues de contrôle (4 vues) | 6 |
| `07_seed_suppliers.sql` | Données des fournisseurs | 7 |
| `08_seed_test_data.sql` | Jeu de données de test complet | 8 |
| `99_rollback.sql` | Script de suppression complète | - |
| `install_database.bat` | Script d'installation automatique (Windows) | - |

---

## 🗃️ Structure de la Base de Données

### Tables de Référence (5 tables)

1. **`address`** - Adresses partagées (fournisseurs et clients)
2. **`supplier`** - Fournisseurs (Bruneau, Office Depot, Henry Schein, etc.)
3. **`supplier_email`** - Emails multiples par fournisseur
4. **`customer`** - Clients (cabinet dentaire)
5. **`product`** - Catalogue produits par fournisseur

### Tables Transactionnelles (6 tables)

6. **`purchase_order`** - Bons de commande
7. **`purchase_order_line`** - Lignes de commande
8. **`delivery_note`** - Bons de livraison
9. **`delivery_line`** - Lignes de livraison
10. **`supplier_invoice`** - Factures fournisseurs
11. **`supplier_invoice_line`** - Lignes de facture

### Tables de Communication (2 tables)

12. **`email_message`** - Emails reçus des fournisseurs
13. **`email_attachment`** - Pièces jointes (PDF principalement)

### Vues de Contrôle (4 vues)

1. **`v_order_delivery_gaps`** - Écarts entre commandes et livraisons
2. **`v_delivery_invoice_gaps`** - Écarts entre livraisons et factures
3. **`v_invoice_payment_status`** - Statut des paiements avec calcul des retards
4. **`v_order_summary`** - Synthèse complète des commandes

---

## 🚀 Installation

### Option 1 : Installation Automatique (Windows)

**Pour Windows uniquement** : Double-cliquez sur `install_database.bat`

Ce script exécutera automatiquement tous les fichiers SQL dans le bon ordre.

### Option 2 : Installation Manuelle

#### Prérequis

- PostgreSQL 14+ installé
- Client `psql` disponible en ligne de commande
- Base de données `suivi_commande` créée

#### Étape 1 : Créer la base de données (si nécessaire)

```bash
# Connexion en tant que superuser
psql -h localhost -p 8932 -U postgres

# Dans psql :
CREATE DATABASE suivi_commande
    WITH OWNER = postgres
    ENCODING = 'UTF8'
    LC_COLLATE = 'fr_FR.UTF-8'
    LC_CTYPE = 'fr_FR.UTF-8'
    TEMPLATE = template0;

# Sortir
\q
```

#### Étape 2 : Tester la connexion

```bash
psql -h localhost -p 8932 -U postgres -d suivi_commande -f 00_connection_test.sql
```

#### Étape 3 : Exécuter les scripts dans l'ordre

```bash
# Se placer dans le répertoire database/
cd database

# 1. Configuration du schéma
psql -h localhost -p 8932 -U postgres -d suivi_commande -f 01_create_schema.sql

# 2. Création des tables de référence
psql -h localhost -p 8932 -U postgres -d suivi_commande -f 02_create_tables_reference.sql

# 3. Création des tables transactionnelles
psql -h localhost -p 8932 -U postgres -d suivi_commande -f 03_create_tables_transactions.sql

# 4. Création des tables de communication
psql -h localhost -p 8932 -U postgres -d suivi_commande -f 04_create_tables_communication.sql

# 5. Création des index
psql -h localhost -p 8932 -U postgres -d suivi_commande -f 05_create_indexes.sql

# 6. Création des vues
psql -h localhost -p 8932 -U postgres -d suivi_commande -f 06_create_views.sql

# 7. Insertion des fournisseurs
psql -h localhost -p 8932 -U postgres -d suivi_commande -f 07_seed_suppliers.sql

# 8. Insertion des données de test
psql -h localhost -p 8932 -U postgres -d suivi_commande -f 08_seed_test_data.sql
```

---

## ✅ Vérification de l'Installation

### Vérifier les tables créées

```sql
SELECT table_name, table_type
FROM information_schema.tables
WHERE table_schema = 'public'
ORDER BY table_name;
```

**Résultat attendu** : 13 tables

### Vérifier les vues créées

```sql
SELECT table_name
FROM information_schema.views
WHERE table_schema = 'public'
ORDER BY table_name;
```

**Résultat attendu** : 4 vues

### Vérifier les données de test

```sql
-- Fournisseurs
SELECT COUNT(*) FROM supplier;  -- Attendu : 5

-- Produits
SELECT COUNT(*) FROM product;  -- Attendu : 16

-- Commandes
SELECT COUNT(*) FROM purchase_order;  -- Attendu : 5

-- Livraisons
SELECT COUNT(*) FROM delivery_note;  -- Attendu : 4

-- Factures
SELECT COUNT(*) FROM supplier_invoice;  -- Attendu : 3

-- Emails
SELECT COUNT(*) FROM email_message;  -- Attendu : 5
```

### Tester les vues de contrôle

```sql
-- Écarts commandes/livraisons (doit montrer les écarts Henry Schein)
SELECT * FROM v_order_delivery_gaps;

-- Statut des paiements (doit montrer la facture Office Depot en retard)
SELECT invoice_number, supplier_name, total_ttc, payment_status, days_overdue
FROM v_invoice_payment_status
WHERE payment_status = 'OVERDUE';

-- Synthèse des commandes
SELECT external_order_ref, supplier_name, delivery_status, invoice_status
FROM v_order_summary;
```

---

## 🔄 Réinitialisation de la Base

### Supprimer toutes les tables et données

```bash
psql -h localhost -p 8932 -U postgres -d suivi_commande -f 99_rollback.sql
```

⚠️ **ATTENTION** : Ce script supprime TOUTES les tables, vues et données !

Après le rollback, vous pouvez réexécuter les scripts de création depuis le début.

---

## 📊 Données de Test

Le script `08_seed_test_data.sql` crée **5 scénarios de test** :

### Scénario 1 : Commande Complète (Bruneau)
- ✅ Commande → Livraison → Facture
- ✅ Cycle complet sans écart
- ✅ Facture payée

### Scénario 2 : Livraison Partielle (Henry Schein)
- ⚠️ Commande → Livraison partielle
- ⚠️ Écarts détectables dans `v_order_delivery_gaps`
- ⏳ Pas encore facturé

### Scénario 3 : Facture en Retard (Office Depot)
- ✅ Commande → Livraison → Facture
- ⚠️ Facture en retard de paiement
- ⚠️ Visible dans `v_invoice_payment_status`

### Scénario 4 : Commande Non Livrée (GACD)
- ⏳ Commande confirmée
- ⏳ Pas encore de livraison
- ⏳ Écart total dans `v_order_delivery_gaps`

### Scénario 5 : Matériel Coûteux (Sopro)
- ✅ Équipement (caméra intra-orale)
- ✅ Livré et facturé
- ✅ Facture payée par virement

---

## 🛠️ Maintenance

### Mise à jour des statistiques

```sql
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
```

### Vérifier les index

```sql
SELECT
    schemaname,
    tablename,
    indexname,
    indexdef
FROM pg_indexes
WHERE schemaname = 'public'
ORDER BY tablename, indexname;
```

### Vérifier les contraintes de clés étrangères

```sql
SELECT
    tc.table_name,
    tc.constraint_name,
    tc.constraint_type,
    kcu.column_name,
    ccu.table_name AS foreign_table_name,
    ccu.column_name AS foreign_column_name
FROM information_schema.table_constraints AS tc
JOIN information_schema.key_column_usage AS kcu
    ON tc.constraint_name = kcu.constraint_name
    AND tc.table_schema = kcu.table_schema
JOIN information_schema.constraint_column_usage AS ccu
    ON ccu.constraint_name = tc.constraint_name
    AND ccu.table_schema = tc.table_schema
WHERE tc.constraint_type = 'FOREIGN KEY'
    AND tc.table_schema = 'public'
ORDER BY tc.table_name, tc.constraint_name;
```

---

## 📝 Notes Importantes

### Triggers Automatiques

- **`update_updated_at_column()`** : Met à jour automatiquement le champ `updated_at` lors de modifications
- **`update_received_date()`** : Extrait la date de `received_at` pour `email_message`

### Contraintes de Validation

- **Statuts de commande** : `confirmed`, `delivered`, `invoiced`, `cancelled`
- **Statuts de paiement** : `OPEN`, `PENDING`, `PAID`, `OVERDUE`, `CANCELLED`
- **Types de document** : `INVOICE`, `CREDIT_NOTE`, `PROFORMA`
- **Types d'email** : `ORDER_CONFIRMATION`, `DELIVERY_NOTIFICATION`, `INVOICE`, `PAYMENT_REMINDER`, `GENERAL`, `OTHER`

### Champs JSONB

- **`email_attachment.extracted_data`** : Stocke les données extraites des PDF (format flexible)
- Index GIN créé pour recherche rapide

---

## 🆘 Dépannage

### Erreur de connexion

```
psql: error: connection to server at "localhost" (::1), port 8932 failed
```

**Solution** : Vérifiez que PostgreSQL est démarré sur le port 8932

### Erreur d'extension

```
ERROR: permission denied to create extension "uuid-ossp"
```

**Solution** : Connectez-vous en tant que superuser ou créez les extensions manuellement

### Erreur de séquence

```
ERROR: duplicate key value violates unique constraint
```

**Solution** : Réinitialisez les séquences avec `99_rollback.sql` puis réinstallez

---

## 📞 Support

Pour toute question ou problème :
- Consultez les commentaires dans les fichiers SQL
- Vérifiez les contraintes et triggers dans la base
- Examinez les logs PostgreSQL

---

## 📜 Licence

Projet propriétaire - Cabinet dentaire Dr. Martin

---

**Version** : 1.0
**Date** : Janvier 2025
**Auteur** : Développé avec Claude Code
