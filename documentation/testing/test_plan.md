# Plan de Tests - Système Suivi Commandes

## Objectifs des Tests

- Vérifier que tous les composants sont installés correctement
- Valider le fonctionnement de bout en bout
- Détecter les problèmes avant la mise en production
- Documenter les résultats

---

## Types de Tests

### 1. Tests Unitaires
Tests des composants individuels :
- Connexion PostgreSQL
- Scripts Python d'extraction
- Templates fournisseurs

### 2. Tests d'Intégration
Tests des interactions entre composants :
- n8n → PostgreSQL
- n8n → Scripts Python → PostgreSQL
- Gmail → n8n

### 3. Tests End-to-End
Tests complets du workflow :
- Email reçu → Traité → Données en base
- PDF reçu → Extrait → Données en base

### 4. Tests de Performance
- Volume d'emails
- Temps d'extraction
- Temps de requête

---

## Tests Unitaires

### Test 1 : Connexion PostgreSQL

**Objectif** : Vérifier la connexion à la base

**Procédure** :
```bash
psql -h localhost -p 8932 -U postgres -d suivi_commande -c "SELECT version();"
```

**Résultat attendu** : Version PostgreSQL affichée

**Critères de succès** :
- ✅ Connexion réussie
- ✅ Base de données accessible
- ✅ Pas d'erreur d'authentification

---

### Test 2 : Tables Créées

**Objectif** : Vérifier que toutes les tables existent

**Procédure** :
```sql
SELECT table_name
FROM information_schema.tables
WHERE table_schema = 'public'
ORDER BY table_name;
```

**Résultat attendu** : Liste des 11 tables principales

**Critères de succès** :
- ✅ supplier
- ✅ customer
- ✅ product
- ✅ purchase_order
- ✅ purchase_order_item
- ✅ delivery_note
- ✅ delivery_note_item
- ✅ supplier_invoice
- ✅ invoice_item
- ✅ email_message
- ✅ email_attachment

---

### Test 3 : Vues Créées

**Objectif** : Vérifier que toutes les vues existent

**Procédure** :
```sql
SELECT table_name
FROM information_schema.views
WHERE table_schema = 'public'
ORDER BY table_name;
```

**Résultat attendu** : 4 vues

**Critères de succès** :
- ✅ v_order_delivery_gaps
- ✅ v_delivery_invoice_gaps
- ✅ v_invoice_payment_status
- ✅ v_order_summary

---

### Test 4 : Index Créés

**Objectif** : Vérifier les index pour les performances

**Procédure** :
```sql
SELECT
    tablename,
    indexname
FROM pg_indexes
WHERE schemaname = 'public'
ORDER BY tablename, indexname;
```

**Résultat attendu** : Au moins 15 index

**Critères de succès** :
- ✅ Index sur clés primaires
- ✅ Index sur clés étrangères
- ✅ Index sur colonnes fréquemment recherchées

---

### Test 5 : Scripts Python

**Objectif** : Vérifier que les scripts Python s'exécutent

**Procédure** :
```bash
python python_wrapper/run_bl_extraction.py --help
python python_wrapper/run_invoice_extraction.py --help
```

**Résultat attendu** : Aide affichée

**Critères de succès** :
- ✅ Scripts exécutables
- ✅ Packages Python installés
- ✅ Pas d'erreur d'import

---

### Test 6 : Tesseract OCR

**Objectif** : Vérifier que Tesseract fonctionne

**Procédure** :
```bash
tesseract --version
tesseract --list-langs
```

**Résultat attendu** : Version affichée, langue 'fra' disponible

**Critères de succès** :
- ✅ Tesseract installé
- ✅ Pack français installé
- ✅ Pas d'erreur

---

## Tests d'Intégration

### Test 7 : n8n → PostgreSQL

**Objectif** : Vérifier que n8n peut se connecter à PostgreSQL

**Procédure** :
1. Ouvrir n8n (http://localhost:5678)
2. Créer un workflow test
3. Ajouter un nœud PostgreSQL
4. Configurer avec la credential
5. Exécuter une requête simple : `SELECT 1`

**Résultat attendu** : Résultat `1` retourné

**Critères de succès** :
- ✅ Connexion réussie
- ✅ Requête exécutée
- ✅ Résultat correct

---

### Test 8 : n8n → Python

**Objectif** : Vérifier que n8n peut exécuter les scripts Python

**Procédure** :
1. Créer un workflow test
2. Ajouter un nœud "Execute Command"
3. Commande : `python --version`
4. Exécuter

**Résultat attendu** : Version Python affichée

**Critères de succès** :
- ✅ Python accessible depuis n8n
- ✅ Version correcte (3.9+)

---

### Test 9 : Gmail → n8n

**Objectif** : Vérifier que n8n peut lire Gmail

**Procédure** :
1. Configurer Gmail OAuth2 credential
2. Créer workflow avec Gmail Trigger
3. Exécuter manuellement

**Résultat attendu** : Emails récents récupérés

**Critères de succès** :
- ✅ Authentification réussie
- ✅ Emails lus
- ✅ Pièces jointes détectées

---

## Tests End-to-End

### Test 10 : Traitement Email Complet

**Objectif** : Tester le workflow complet de traitement d'email

**Procédure** :
1. Envoyer un email de test avec un PDF à l'adresse configurée
2. Attendre le traitement (5-10 minutes)
3. Vérifier dans PostgreSQL

**Vérifications** :
```sql
-- Email enregistré
SELECT * FROM email_message
WHERE subject LIKE '%TEST%'
ORDER BY received_at DESC
LIMIT 1;

-- Pièce jointe enregistrée
SELECT * FROM email_attachment
WHERE email_id IN (
    SELECT email_id FROM email_message
    WHERE subject LIKE '%TEST%'
)
ORDER BY created_at DESC;
```

**Critères de succès** :
- ✅ Email détecté
- ✅ Email enregistré en base
- ✅ Pièce jointe enregistrée
- ✅ Type d'email détecté (BL ou INVOICE)

---

### Test 11 : Extraction BL Complète

**Objectif** : Tester l'extraction d'un bon de livraison

**Prérequis** : PDF de test d'un BL

**Procédure** :
1. Exécuter manuellement :
   ```bash
   python python_wrapper/run_bl_extraction.py "test_data/sample_bl.pdf" 1
   ```
2. Vérifier la sortie JSON
3. Envoyer par email et vérifier l'intégration complète

**Résultat attendu** :
```json
{
  "delivery_number": "BL-12345",
  "delivery_date": "2024-01-15",
  "items": [
    {
      "product_ref": "PROD-001",
      "quantity": 10,
      "unit_price": 99.99
    }
  ]
}
```

**Critères de succès** :
- ✅ PDF lu correctement
- ✅ Données extraites
- ✅ JSON valide
- ✅ Données en base (si intégration complète)

---

### Test 12 : Extraction Facture Complète

**Objectif** : Tester l'extraction d'une facture

**Prérequis** : PDF de test d'une facture

**Procédure** :
1. Exécuter manuellement :
   ```bash
   python python_wrapper/run_invoice_extraction.py "test_data/sample_invoice.pdf" 1
   ```
2. Vérifier la sortie JSON
3. Envoyer par email et vérifier l'intégration complète

**Résultat attendu** :
```json
{
  "invoice_number": "FAC-2024-001",
  "invoice_date": "2024-01-15",
  "due_date": "2024-02-15",
  "total_ht": 1000.00,
  "total_ttc": 1200.00
}
```

**Critères de succès** :
- ✅ PDF lu correctement
- ✅ Données extraites
- ✅ JSON valide
- ✅ Calculs corrects (TVA)
- ✅ Données en base (si intégration complète)

---

### Test 13 : Détection d'Écarts

**Objectif** : Vérifier que les écarts sont détectés

**Procédure** :
1. Insérer des données de test avec écarts volontaires
2. Consulter les vues de contrôle

**Données de test** :
```sql
-- Commande : 100 unités
INSERT INTO purchase_order_item (po_id, product_ref, quantity, unit_price)
VALUES (1, 'PROD-001', 100, 10.00);

-- Livraison : 90 unités (écart)
INSERT INTO delivery_note_item (delivery_id, product_ref, quantity, unit_price)
VALUES (1, 'PROD-001', 90, 10.00);
```

**Vérification** :
```sql
SELECT * FROM v_order_delivery_gaps
WHERE product_ref = 'PROD-001';
```

**Résultat attendu** : Écart de 10 unités détecté

**Critères de succès** :
- ✅ Écart détecté
- ✅ Pourcentage calculé
- ✅ Vue fonctionnelle

---

## Tests de Performance

### Test 14 : Volume d'Emails

**Objectif** : Tester avec un volume important

**Procédure** :
1. Envoyer 100 emails de test
2. Mesurer le temps de traitement
3. Vérifier l'utilisation CPU/RAM

**Métriques** :
- Temps total de traitement
- Temps moyen par email
- Utilisation mémoire PostgreSQL
- Utilisation CPU

**Critères de succès** :
- ✅ Tous les emails traités
- ✅ Temps < 1 minute par email
- ✅ Pas d'erreur mémoire
- ✅ Système stable

---

### Test 15 : Requêtes Lourdes

**Objectif** : Tester les performances des requêtes

**Procédure** :
```sql
EXPLAIN ANALYZE
SELECT * FROM v_order_summary
WHERE order_date >= '2024-01-01';
```

**Critères de succès** :
- ✅ Temps d'exécution < 1 seconde
- ✅ Index utilisés
- ✅ Plan d'exécution optimal

---

## Tests de Sécurité

### Test 16 : Accès Non Autorisé

**Objectif** : Vérifier que la base est sécurisée

**Procédure** :
1. Tenter connexion sans mot de passe
2. Tenter connexion depuis IP externe (si applicable)
3. Vérifier les permissions

**Critères de succès** :
- ✅ Connexion sans mot de passe refusée
- ✅ Connexion externe bloquée (si configuré)
- ✅ Permissions appropriées

---

### Test 17 : Injection SQL

**Objectif** : Vérifier la protection contre injection SQL

**Procédure** :
Tester avec des inputs malveillants dans n8n :
```
'; DROP TABLE supplier; --
```

**Critères de succès** :
- ✅ Requête échoue
- ✅ Table non supprimée
- ✅ Erreur capturée

---

## Tests de Récupération

### Test 18 : Backup et Restauration

**Objectif** : Vérifier que les backups fonctionnent

**Procédure** :
1. Créer un backup :
   ```bash
   ./documentation/maintenance/backup_database.sh
   ```
2. Créer une base de test
3. Restaurer le backup
4. Vérifier les données

**Critères de succès** :
- ✅ Backup créé
- ✅ Restauration réussie
- ✅ Données intègres
- ✅ Pas de corruption

---

## Checklist Générale

### Avant de Commencer
- [ ] PostgreSQL installé et démarré
- [ ] Python 3.9+ installé
- [ ] Packages Python installés
- [ ] Tesseract OCR installé
- [ ] n8n installé et démarré
- [ ] Gmail API configurée

### Tests Unitaires (1-6)
- [ ] Test 1 : Connexion PostgreSQL ✅
- [ ] Test 2 : Tables créées ✅
- [ ] Test 3 : Vues créées ✅
- [ ] Test 4 : Index créés ✅
- [ ] Test 5 : Scripts Python ✅
- [ ] Test 6 : Tesseract OCR ✅

### Tests d'Intégration (7-9)
- [ ] Test 7 : n8n → PostgreSQL ✅
- [ ] Test 8 : n8n → Python ✅
- [ ] Test 9 : Gmail → n8n ✅

### Tests End-to-End (10-13)
- [ ] Test 10 : Traitement email complet ✅
- [ ] Test 11 : Extraction BL complète ✅
- [ ] Test 12 : Extraction facture complète ✅
- [ ] Test 13 : Détection d'écarts ✅

### Tests de Performance (14-15)
- [ ] Test 14 : Volume d'emails ✅
- [ ] Test 15 : Requêtes lourdes ✅

### Tests de Sécurité (16-17)
- [ ] Test 16 : Accès non autorisé ✅
- [ ] Test 17 : Injection SQL ✅

### Tests de Récupération (18)
- [ ] Test 18 : Backup et restauration ✅

---

## Rapport de Tests

### Modèle de Rapport

```markdown
# Rapport de Tests - [Date]

## Environnement
- OS : Windows 11 / Ubuntu 22.04
- PostgreSQL : 14.10
- Python : 3.11.5
- n8n : 1.19.0

## Résumé
- Tests exécutés : XX/18
- Tests réussis : XX
- Tests échoués : XX
- Taux de réussite : XX%

## Détails

### Tests Réussis
- Test 1 : Connexion PostgreSQL ✅
- Test 2 : Tables créées ✅
- ...

### Tests Échoués
- Test X : [Nom du test] ❌
  - Erreur : [Description]
  - Action : [Correction apportée]

## Recommandations
- [Liste des améliorations suggérées]

## Conclusion
Le système est prêt pour la production / nécessite des corrections.
```

---

## Automatisation

Script pour exécuter tous les tests automatiques :
```bash
python documentation/testing/test_end_to_end.py
```

Voir : [test_end_to_end.py](test_end_to_end.py)
