# 📦 Intégration Python ↔ n8n - Partie 4/5

## 🎯 Vue d'ensemble

Ce dossier contient l'intégration entre les scripts Python d'extraction et n8n, permettant d'automatiser le traitement des documents (bons de livraison et factures) via des workflows.

## 📁 Structure du projet

```
integration/
├── python_wrapper/              # Wrappers Python pour n8n
│   ├── run_bl_extraction.py     # Extraction BL (CLI)
│   ├── run_invoice_extraction.py # Extraction facture (CLI)
│   ├── api_server.py            # API Flask (optionnel)
│   └── requirements.txt         # Dépendances Python
│
├── n8n_workflows/               # Workflows n8n (format JSON)
│   ├── 02_bl_extraction.json    # Workflow extraction BL
│   ├── 03_invoice_extraction.json # Workflow extraction facture
│   ├── 04_reconciliation.json   # Rapprochements quotidiens
│   └── 05_payment_tracking.json # Suivi des paiements
│
├── node_code/                   # Code JavaScript pour n8n
│   ├── validate_bl_data.js      # Validation données BL
│   ├── validate_invoice_data.js # Validation données facture
│   └── check_reconciliation.js  # Fonctions de rapprochement
│
└── README.md                    # Ce fichier
```

---

## 🚀 Installation

### Prérequis

Avant d'installer cette partie, assurez-vous que :

- ✅ **Partie 1** : Base de données PostgreSQL installée et configurée
- ✅ **Partie 2** : Scripts Python d'extraction créés dans `python_scripts/`
- ✅ **Partie 3** : Workflow Email Processing configuré dans n8n
- ✅ **n8n** : Version >= 1.0.0 installée et accessible
- ✅ **Python** : Version >= 3.8 accessible depuis n8n

### Étape 1 : Installation des dépendances Python

```bash
# Se placer dans le dossier python_wrapper
cd integration/python_wrapper

# Installer les dépendances (Flask pour l'API optionnelle)
pip install -r requirements.txt

# Installer aussi les dépendances des scripts d'extraction
pip install -r ../../python_scripts/requirements.txt
```

### Étape 2 : Rendre les scripts exécutables (Linux/Mac)

```bash
chmod +x run_bl_extraction.py
chmod +x run_invoice_extraction.py
chmod +x api_server.py
```

### Étape 3 : Test des wrappers Python

```bash
# Test extraction BL (remplacer les chemins par vos fichiers de test)
python run_bl_extraction.py /path/to/test_bl.pdf 1

# Test extraction facture
python run_invoice_extraction.py /path/to/test_invoice.pdf 1

# Vous devriez obtenir une sortie JSON
```

### Étape 4 : Import des workflows n8n

#### Méthode 1 : Interface Web n8n

1. Ouvrir n8n dans votre navigateur
2. Cliquer sur **"Workflows"** → **"Import from File"**
3. Sélectionner chaque fichier JSON dans `n8n_workflows/`
4. Importer les workflows dans cet ordre :
   - `02_bl_extraction.json`
   - `03_invoice_extraction.json`
   - `04_reconciliation.json`
   - `05_payment_tracking.json`

#### Méthode 2 : CLI n8n (si disponible)

```bash
n8n import:workflow --input=n8n_workflows/02_bl_extraction.json
n8n import:workflow --input=n8n_workflows/03_invoice_extraction.json
n8n import:workflow --input=n8n_workflows/04_reconciliation.json
n8n import:workflow --input=n8n_workflows/05_payment_tracking.json
```

---

## ⚙️ Configuration

### Configuration des Credentials dans n8n

Avant d'activer les workflows, configurez les credentials :

#### 1. PostgreSQL Connection

- **Name** : `PostgreSQL account`
- **Host** : `localhost` (ou votre serveur PostgreSQL)
- **Database** : `suivi_commandes`
- **User** : `suivi_user`
- **Password** : (votre mot de passe)
- **Port** : `5432`

#### 2. SMTP Email (pour les alertes)

- **Name** : `SMTP account`
- **Host** : `smtp.votreentreprise.com`
- **Port** : `587`
- **User** : `noreply@votreentreprise.com`
- **Password** : (votre mot de passe SMTP)
- **Secure** : `TLS`

### Configuration des chemins dans les workflows

**IMPORTANT** : Dans chaque workflow, vous devez remplacer `/path/to/` par le chemin absolu vers votre projet.

#### Fichiers à modifier :

1. **02_bl_extraction.json** - Node "Python BL Extraction"
2. **03_invoice_extraction.json** - Node "Python Invoice Extraction"

Ouvrir le workflow dans n8n et modifier le node "Execute Command" :

```bash
# Remplacer ceci :
python3 /path/to/integration/python_wrapper/run_bl_extraction.py ...

# Par le chemin absolu réel, exemple :
python3 /home/user/suivi_commandes/integration/python_wrapper/run_bl_extraction.py ...
```

### Configuration des emails

Dans chaque workflow, modifiez les adresses email :

- **Workflow 02 & 03** : `admin@votreentreprise.com`
- **Workflow 04** : `approvisionnement@votreentreprise.com`, `comptabilite@votreentreprise.com`
- **Workflow 05** : `comptabilite@votreentreprise.com`, `direction@votreentreprise.com`

---

## 📖 Guide d'utilisation

### Option A : Utilisation avec les scripts CLI (Recommandé)

C'est la méthode utilisée par défaut dans les workflows n8n.

**Avantages** :
- ✅ Pas de serveur supplémentaire à maintenir
- ✅ Plus simple à configurer
- ✅ Appels directs depuis n8n

**Inconvénients** :
- ⚠️ Python doit être dans le PATH de n8n
- ⚠️ Légèrement plus lent (démarrage processus)

**Exemple d'appel** :

```bash
python3 run_bl_extraction.py "/data/attachments/bl_123.pdf" 1 456 789

# Arguments :
# 1. /data/attachments/bl_123.pdf  -> Chemin du PDF
# 2. 1                              -> supplier_id
# 3. 456                            -> email_id (optionnel)
# 4. 789                            -> attachment_id (optionnel)

# Sortie JSON sur stdout :
{
  "success": true,
  "confidence": 0.95,
  "delivery_id": 123,
  "database_saved": true,
  "data": { ... }
}
```

### Option B : Utilisation avec l'API Flask (Optionnel)

Si vous préférez une architecture REST API.

**Démarrage du serveur** :

```bash
cd integration/python_wrapper

# Démarrage simple
python api_server.py

# Démarrage avec configuration
FLASK_HOST=0.0.0.0 FLASK_PORT=5000 python api_server.py

# En production (avec gunicorn)
gunicorn -w 4 -b 0.0.0.0:5000 api_server:app
```

**Endpoints disponibles** :

```bash
# Health check
GET http://localhost:5000/health

# Extraction BL
POST http://localhost:5000/extract/delivery-note
Content-Type: application/json
{
  "pdf_path": "/path/to/bl.pdf",
  "supplier_id": 1,
  "email_id": 456,
  "attachment_id": 789
}

# Extraction Facture
POST http://localhost:5000/extract/invoice
Content-Type: application/json
{
  "pdf_path": "/path/to/invoice.pdf",
  "supplier_id": 1,
  "email_id": 456,
  "attachment_id": 789
}
```

**Modification des workflows pour utiliser l'API** :

Dans n8n, remplacer le node "Execute Command" par "HTTP Request" :

```json
{
  "method": "POST",
  "url": "http://localhost:5000/extract/delivery-note",
  "body": {
    "pdf_path": "={{ $json.storage_path }}",
    "supplier_id": "={{ $json.supplier_id }}",
    "email_id": "={{ $json.email_id }}",
    "attachment_id": "={{ $json.attachment_id }}"
  }
}
```

---

## 🔄 Description des Workflows

### Workflow 02 : Extraction Bon de Livraison

**Déclencheur** : Webhook (appelé depuis Workflow 01 - Email Processing)

**Flux** :
1. Réception du webhook avec `attachment_id`
2. Récupération des détails de l'attachment depuis PostgreSQL
3. Appel du script Python d'extraction
4. Parsing du résultat JSON
5. Validation des données extraites
6. Si succès → Sauvegarde en DB + Réponse OK
7. Si échec → Email d'alerte + Réponse erreur

**URL Webhook** : `http://your-n8n-url/webhook/extract-bl`

### Workflow 03 : Extraction Facture

**Déclencheur** : Webhook (appelé depuis Workflow 01 - Email Processing)

**Flux** : Similaire au Workflow 02, avec validations renforcées :
- Vérification cohérence totaux (HT + TVA = TTC)
- Validation dates (invoice_date <= due_date)
- Seuil de confiance plus élevé (90% vs 80%)

**URL Webhook** : `http://your-n8n-url/webhook/extract-invoice`

### Workflow 04 : Rapprochements et Contrôles

**Déclencheur** : Schedule (quotidien à 8h)

**Vérifications effectuées** :
1. **Écarts Commandes/Livraisons** : Articles commandés non livrés
2. **Écarts Livraisons/Factures** : Différences entre BL et factures
3. **Factures en retard** : Factures dépassant la date d'échéance

**Emails envoyés** :
- Rapport écarts livraison → Approvisionnement
- Rapport écarts facturation → Comptabilité
- Rapport quotidien consolidé → Direction

### Workflow 05 : Suivi des Paiements

**Déclencheur** : Schedule (quotidien à 9h)

**Vérifications effectuées** :
1. **Factures à échéance proche** : J-3 jours
2. **Factures en retard** : Par niveau d'urgence
   - 🚨 Critique : > 30 jours
   - 🔴 Urgent : 15-30 jours
   - 🟠 Attention : 7-14 jours
   - 🟡 À surveiller : 1-6 jours
3. **Statistiques globales** : Vue d'ensemble des paiements

**Emails envoyés** :
- Rappel paiements à venir → Comptabilité
- Alerte retards (haute priorité) → Comptabilité + Direction
- Rapport quotidien → Direction

---

## 🧪 Tests et Validation

### Test des wrappers Python

```bash
# Test avec fichier PDF de test
cd integration/python_wrapper

# Test BL
python run_bl_extraction.py ../../test_data/bl_sample.pdf 1

# Vérifier :
# - Sortie JSON valide
# - "success": true
# - "confidence" >= 0.80
# - "delivery_id" présent si DB accessible

# Test facture
python run_invoice_extraction.py ../../test_data/invoice_sample.pdf 1

# Vérifier :
# - Sortie JSON valide
# - "success": true
# - "confidence" >= 0.90
# - Cohérence totaux
```

### Test des workflows n8n

#### Test manuel dans n8n :

1. Ouvrir le workflow dans n8n
2. Cliquer sur "Execute Workflow"
3. Vérifier chaque node :
   - ✅ Node vert = succès
   - ❌ Node rouge = erreur
4. Inspecter les données entre chaque node

#### Test via Webhook :

```bash
# Test Workflow 02 (BL)
curl -X POST http://your-n8n-url/webhook/extract-bl \
  -H "Content-Type: application/json" \
  -d '{"attachment_id": 123}'

# Test Workflow 03 (Facture)
curl -X POST http://your-n8n-url/webhook/extract-invoice \
  -H "Content-Type: application/json" \
  -d '{"attachment_id": 456}'
```

### Test des validations JavaScript

Les fichiers dans `node_code/` peuvent être testés directement dans n8n :

1. Créer un workflow de test
2. Ajouter un node "Code"
3. Copier le contenu du fichier `.js`
4. Fournir des données de test
5. Exécuter et vérifier le résultat

---

## 🐛 Dépannage

### Problème : "Module not found" dans Python

**Cause** : Les scripts d'extraction ne sont pas dans le PATH

**Solution** :
```bash
# Vérifier que python_scripts/ existe
ls -la ../../python_scripts/src

# Installer les modules d'extraction
cd ../../python_scripts
pip install -e .
```

### Problème : "Command not found: python3"

**Cause** : Python n'est pas dans le PATH de n8n

**Solution 1** : Utiliser le chemin absolu
```bash
# Dans le workflow, remplacer :
python3 run_bl_extraction.py

# Par :
/usr/bin/python3 /full/path/to/run_bl_extraction.py
```

**Solution 2** : Ajouter Python au PATH système
```bash
# Linux
export PATH=$PATH:/usr/bin/python3

# Windows
set PATH=%PATH%;C:\Python39
```

### Problème : "Database connection failed"

**Cause** : Credentials PostgreSQL incorrects dans n8n

**Solution** :
1. Vérifier les credentials dans n8n
2. Tester la connexion : `psql -U suivi_user -d suivi_commandes`
3. Vérifier que PostgreSQL est démarré

### Problème : Workflow n8n ne s'exécute pas

**Causes possibles** :
- ⚠️ Workflow désactivé dans n8n
- ⚠️ Credentials manquants
- ⚠️ Schedule non configuré

**Solution** :
1. Activer le workflow (toggle en haut à droite)
2. Vérifier tous les credentials
3. Pour les schedules : vérifier l'expression cron

### Problème : Emails non envoyés

**Cause** : SMTP credentials incorrects

**Solution** :
1. Tester SMTP manuellement :
```bash
telnet smtp.server.com 587
```
2. Vérifier credentials dans n8n
3. Vérifier firewall (port 587/465)

---

## 📊 Monitoring et Logs

### Logs Python

Les wrappers Python loguent sur `stderr` :

```bash
# Rediriger stderr vers un fichier
python run_bl_extraction.py ... 2>> extraction.log
```

Messages typiques :
- `✓` : Succès
- `✗` : Erreur
- `⚠` : Warning

### Logs n8n

Dans l'interface n8n :
1. Aller dans **"Executions"**
2. Voir l'historique de toutes les exécutions
3. Cliquer sur une exécution pour voir les détails

### Logs API Flask

Si vous utilisez l'API Flask :

```bash
# Logs console
python api_server.py

# Logs fichier
python api_server.py >> api.log 2>&1
```

---

## 🔐 Sécurité

### Recommandations :

1. **Ne jamais commiter** :
   - Mots de passe dans les fichiers
   - Tokens d'API
   - Credentials PostgreSQL

2. **Utiliser des variables d'environnement** :
```bash
export DB_PASSWORD="your_password"
export SMTP_PASSWORD="your_password"
```

3. **Restreindre les accès** :
   - Webhooks n8n : utiliser authentication
   - API Flask : ajouter API key
   - PostgreSQL : user avec permissions limitées

4. **Sauvegardes** :
   - Exporter régulièrement les workflows n8n
   - Backups PostgreSQL quotidiens

---

## 🎓 Pour aller plus loin

### Améliorations possibles :

1. **Haute disponibilité** :
   - Déployer plusieurs instances de l'API Flask
   - Load balancer (nginx)
   - Clustering n8n

2. **Performance** :
   - Cache Redis pour requêtes fréquentes
   - Traitement asynchrone (Celery)
   - Optimisation SQL (index)

3. **Monitoring avancé** :
   - Prometheus + Grafana
   - Alerting (PagerDuty, Slack)
   - Dashboard temps réel

4. **Machine Learning** :
   - Améliorer la confiance d'extraction
   - Détection automatique du type de document
   - Prédiction des erreurs

---

## 📚 Ressources

- **Documentation n8n** : https://docs.n8n.io/
- **Documentation Flask** : https://flask.palletsprojects.com/
- **PostgreSQL** : https://www.postgresql.org/docs/

---

## ✅ Checklist de déploiement

Avant de mettre en production :

- [ ] Python accessible depuis n8n
- [ ] Tous les packages Python installés
- [ ] Base de données PostgreSQL opérationnelle
- [ ] Credentials n8n configurés (PostgreSQL + SMTP)
- [ ] Chemins absolus mis à jour dans les workflows
- [ ] Adresses email mises à jour
- [ ] Tests unitaires passés (wrappers Python)
- [ ] Tests d'intégration passés (workflows n8n)
- [ ] Schedules vérifiés (8h et 9h)
- [ ] Monitoring activé
- [ ] Documentation utilisateur créée
- [ ] Plan de backup en place

---

## 🆘 Support

En cas de problème :

1. Vérifier les logs (Python + n8n)
2. Consulter ce README
3. Tester les composants individuellement
4. Vérifier les prérequis (Parties 1, 2, 3)

---

**Version** : 1.0.0
**Date** : 2025-01-30
**Auteur** : Équipe Suivi Commandes
