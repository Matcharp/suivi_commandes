# 📦 Système de Suivi des Commandes Fournisseurs

Un système d'automatisation complet pour le traitement des emails fournisseurs et l'extraction des données des PDF (bons de livraison et factures).

---

## 🎯 Fonctionnalités

- **📧 Traitement automatique des emails** : Réception et classification automatique des emails fournisseurs
- **📄 Extraction PDF intelligente** : Extraction automatique des données des bons de livraison et factures
- **💾 Stockage structuré** : Base de données PostgreSQL avec schéma optimisé
- **🔍 Détection d'écarts** : Comparaison automatique commande/livraison/facture
- **💰 Suivi des paiements** : Gestion des échéances et détection des retards
- **📊 Vues de contrôle** : Tableaux de bord SQL prêts à l'emploi
- **🔄 Workflows n8n** : Orchestration visuelle et flexible

---

## 📋 Prérequis

### Logiciels Requis

- **PostgreSQL 14+** : Base de données
- **Python 3.9+** : Scripts d'extraction
- **Node.js 16+** : Pour n8n
- **n8n** : Orchestration des workflows
- **Tesseract OCR** : Lecture des PDF scannés

### Comptes Requis

- **Gmail** : Accès aux emails (Gmail API)
- **Google Cloud** : Pour configurer l'accès Gmail API

---

## 🚀 Installation Rapide

### Windows

```cmd
# 1. Vérifier les prérequis
python documentation\installation\requirements_check.py

# 2. Installer automatiquement
documentation\installation\install_all.bat
```

### Linux

```bash
# 1. Vérifier les prérequis
python3 documentation/installation/requirements_check.py

# 2. Installer automatiquement
bash documentation/installation/install_all.sh
```

### Installation Manuelle

Consultez les guides détaillés :
- [Guide d'installation Windows](documentation/installation/INSTALL_WINDOWS.md)
- [Guide d'installation Linux](documentation/installation/INSTALL_LINUX.md)

---

## 🏗️ Architecture

```
┌─────────────────┐
│   Gmail API     │  ← Emails fournisseurs
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│      n8n        │  ← Orchestration
│   (Workflows)   │
└────┬────────┬───┘
     │        │
     │        └──────────┐
     ▼                   ▼
┌─────────┐      ┌──────────────┐
│ Scripts │      │  PostgreSQL  │
│ Python  │──────▶│   Database   │
└─────────┘      └──────────────┘
     │                   │
     └───────────────────┘
         Extraction PDF
```

### Composants

1. **Gmail API** : Récupération des emails
2. **n8n** : Orchestration et workflows
3. **Python** : Extraction des données PDF
4. **PostgreSQL** : Stockage des données
5. **Tesseract OCR** : Reconnaissance de caractères

---

## 📂 Structure du Projet

```
suivi_commandes/
├── database/                      # Scripts SQL
│   ├── 00_connection_test.sql    # Test de connexion
│   ├── 01_create_schema.sql      # Schéma de base
│   ├── 02_create_tables_reference.sql
│   ├── 03_create_tables_transactional.sql
│   ├── 04_create_tables_email.sql
│   ├── 05_create_views.sql       # Vues de contrôle
│   └── 06_create_indexes.sql     # Index de performance
│
├── python_scripts/                # Scripts Python
│   ├── src/
│   │   ├── extractors/           # Extracteurs PDF
│   │   └── templates/            # Templates fournisseurs
│   └── requirements.txt          # Dépendances
│
├── python_wrapper/                # Wrappers pour n8n
│   ├── run_bl_extraction.py      # Extraction BL
│   └── run_invoice_extraction.py # Extraction facture
│
├── n8n_workflows/                 # Workflows n8n
│   ├── 01_email_processing.json
│   ├── 02_bl_extraction.json
│   ├── 03_invoice_extraction.json
│   ├── 04_reconciliation.json
│   └── 05_payment_tracking.json
│
├── documentation/                 # Documentation
│   ├── installation/             # Guides d'installation
│   ├── user_guide/               # Guides utilisateur
│   ├── maintenance/              # Guides maintenance
│   └── testing/                  # Tests et validation
│
├── backups/                       # Sauvegardes (auto-créé)
├── logs/                          # Logs (auto-créé)
└── attachments/                   # PDFs téléchargés (auto-créé)
```

---

## 🎓 Guide de Démarrage

### 1. Installation

Suivez le [Guide d'installation](#-installation-rapide) ci-dessus.

### 2. Configuration

```bash
# Démarrer PostgreSQL (si pas déjà démarré)
# Windows: Services → postgresql-x64-14
# Linux: sudo systemctl start postgresql

# Démarrer n8n
n8n
```

Ouvrir http://localhost:5678

### 3. Import des Workflows

1. Dans n8n, aller dans **Workflows**
2. Cliquer **Import from File**
3. Importer les fichiers depuis `n8n_workflows/` dans l'ordre :
   - 01_email_processing.json
   - 02_bl_extraction.json
   - 03_invoice_extraction.json
   - 04_reconciliation.json
   - 05_payment_tracking.json

### 4. Configuration Gmail API

1. Suivre le guide : [Configuration Gmail API](documentation/user_guide/CONFIGURATION.md#configuration-gmail-api)
2. Dans n8n, configurer la credential Gmail OAuth2
3. Autoriser l'accès

### 5. Test

```bash
# Exécuter les tests
# Windows
documentation\testing\run_all_tests.bat

# Linux
bash documentation/testing/run_all_tests.sh
```

---

## 📖 Documentation

### Pour les Utilisateurs

- [**Manuel Utilisateur**](documentation/user_guide/USER_MANUAL.md) : Guide d'utilisation quotidienne
- [**Guide de Configuration**](documentation/user_guide/CONFIGURATION.md) : Configuration détaillée
- [**FAQ**](documentation/user_guide/FAQ.md) : Questions fréquentes
- [**Dépannage**](documentation/user_guide/TROUBLESHOOTING.md) : Résolution de problèmes

### Pour les Administrateurs

- [**Guide de Maintenance**](documentation/maintenance/MAINTENANCE_GUIDE.md) : Maintenance régulière
- [**Sauvegarde/Restauration**](documentation/maintenance/BACKUP_RESTORE.md) : Gestion des backups

### Pour les Développeurs

- [**Plan de Tests**](documentation/testing/test_plan.md) : Tests et validation
- [**Structure de la Base**](database/) : Schéma et vues SQL

---

## 💡 Utilisation

### Consultation des Emails Traités

```sql
SELECT
  sender_email,
  subject,
  email_type,
  received_at
FROM email_message
WHERE DATE(received_at) = CURRENT_DATE
ORDER BY received_at DESC;
```

### Vérification des Factures en Attente

```sql
SELECT
  invoice_number,
  supplier_name,
  total_ttc,
  due_date,
  days_overdue
FROM v_invoice_payment_status
WHERE payment_status = 'OPEN'
ORDER BY due_date;
```

### Contrôle des Écarts

```sql
-- Écarts Commande/Livraison
SELECT * FROM v_order_delivery_gaps
ORDER BY order_date DESC;

-- Écarts Livraison/Facture
SELECT * FROM v_delivery_invoice_gaps
ORDER BY delivery_date DESC;
```

---

## 🔧 Maintenance

### Sauvegarde Quotidienne

```bash
# Windows
documentation\maintenance\backup_database.bat

# Linux
bash documentation/maintenance/backup_database.sh
```

### Monitoring

```bash
python documentation/maintenance/monitor.py
```

### Nettoyage

```sql
-- Archiver les emails de plus de 6 mois
DELETE FROM email_message
WHERE received_at < NOW() - INTERVAL '6 months';

VACUUM ANALYZE;
```

---

## 🧪 Tests

### Exécuter Tous les Tests

```bash
# Windows
documentation\testing\run_all_tests.bat

# Linux
bash documentation/testing/run_all_tests.sh
```

### Tests Unitaires

```bash
python documentation/testing/test_end_to_end.py
```

### Vérification des Prérequis

```bash
python documentation/installation/requirements_check.py
```

---

## 🎨 Personnalisation

### Ajouter un Nouveau Fournisseur

1. **Dans PostgreSQL** :
   ```sql
   INSERT INTO supplier (name, email, active)
   VALUES ('Nouveau Fournisseur', 'contact@fournisseur.fr', true);
   ```

2. **Créer un template Python** :
   - Copier un template existant dans `python_scripts/src/templates/`
   - Adapter les regex et la structure
   - Enregistrer dans `run_bl_extraction.py`

3. **Redémarrer n8n**

### Modifier les Workflows

Les workflows n8n sont modifiables visuellement via l'interface web :
- http://localhost:5678

### Ajouter des Vues SQL

Éditer `database/05_create_views.sql` et recréer les vues.

---

## 🔒 Sécurité

### Bonnes Pratiques

- ✅ Changer le mot de passe PostgreSQL par défaut (`admin`)
- ✅ Activer l'authentification n8n (variable `N8N_BASIC_AUTH_ACTIVE`)
- ✅ Limiter l'accès PostgreSQL à localhost
- ✅ Sauvegarder régulièrement
- ✅ Utiliser HTTPS pour n8n en production

### Configuration Firewall

```bash
# Linux (UFW)
sudo ufw allow from 127.0.0.1 to any port 8932  # PostgreSQL
sudo ufw allow from 127.0.0.1 to any port 5678  # n8n
```

---

## 🐛 Dépannage

### Problèmes Courants

| Problème | Solution |
|----------|----------|
| PostgreSQL refuse la connexion | Vérifier que le service est démarré |
| n8n ne démarre pas | Vérifier que le port 5678 est libre |
| PDF non extrait | Vérifier que Tesseract est installé |
| Email non récupéré | Vérifier les credentials Gmail OAuth2 |

Consultez le [Guide de Dépannage](documentation/user_guide/TROUBLESHOOTING.md) complet.

---

## 📊 Statistiques

Le système peut gérer :
- ✅ 1000-2000 emails par jour (configuration par défaut)
- ✅ 5000-10000 emails par jour (optimisé)
- ✅ Plusieurs fournisseurs simultanément
- ✅ PDFs multi-pages
- ✅ PDFs scannés (OCR)

---

## 🗺️ Roadmap

### Fonctionnalités Prévues

- [ ] Interface web de consultation
- [ ] API REST
- [ ] Alertes email automatiques
- [ ] Rapports PDF automatiques
- [ ] Intégration ERP
- [ ] Machine Learning pour extraction
- [ ] Support multi-langues
- [ ] Application mobile

---

## 🤝 Contribution

Les contributions sont les bienvenues !

### Comment Contribuer

1. Fork le projet
2. Créer une branche (`git checkout -b feature/amelioration`)
3. Commit les changements (`git commit -m 'Ajout fonctionnalité'`)
4. Push vers la branche (`git push origin feature/amelioration`)
5. Ouvrir une Pull Request

### Domaines de Contribution

- **Templates fournisseurs** : Nouveaux templates d'extraction
- **Documentation** : Améliorations et traductions
- **Tests** : Nouveaux tests et cas d'usage
- **Optimisations** : Performance et sécurité
- **Bugs** : Corrections et améliorations

---

## 📜 Licence

Ce projet est open-source et utilise des composants sous licences libres :
- PostgreSQL : PostgreSQL License
- Python : PSF License
- n8n : Fair-code (Sustainable Use License)
- Tesseract : Apache License 2.0

---

## 👥 Support

### Documentation

- [Manuel Utilisateur](documentation/user_guide/USER_MANUAL.md)
- [FAQ](documentation/user_guide/FAQ.md)
- [Dépannage](documentation/user_guide/TROUBLESHOOTING.md)

### Communautés

- n8n Forum : https://community.n8n.io/
- PostgreSQL : https://www.postgresql.org/support/

---

## 🙏 Remerciements

Ce projet utilise les technologies suivantes :

- **PostgreSQL** : Base de données relationnelle puissante
- **Python** : Langage de programmation polyvalent
- **n8n** : Plateforme d'automatisation open-source
- **Tesseract OCR** : Moteur OCR open-source
- **pdfplumber** : Extraction de données PDF
- **pytesseract** : Wrapper Python pour Tesseract

---

## 📞 Contact

Pour toute question ou suggestion :

- 📧 Email : [Votre Email]
- 🐛 Issues : [GitHub Issues]
- 💬 Discussions : [GitHub Discussions]

---

## ⚡ Démarrage Rapide en 5 Minutes

```bash
# 1. Vérifier les prérequis
python documentation/installation/requirements_check.py

# 2. Installer (Windows)
documentation\installation\install_all.bat

# 3. Démarrer n8n
n8n

# 4. Ouvrir http://localhost:5678

# 5. Importer les workflows et configurer Gmail OAuth2
```

**C'est tout !** 🎉

---

## 📈 Tableau de Bord Rapide

```sql
-- Vue d'ensemble quotidienne
SELECT
  'Emails traités' as metric,
  COUNT(*)::text as value
FROM email_message
WHERE DATE(received_at) = CURRENT_DATE

UNION ALL

SELECT
  'PDFs extraits',
  COUNT(*)::text
FROM email_attachment
WHERE DATE(created_at) = CURRENT_DATE
  AND processing_status = 'COMPLETED'

UNION ALL

SELECT
  'Factures en retard',
  COUNT(*)::text
FROM v_invoice_payment_status
WHERE payment_category = 'OVERDUE';
```

---

**Bonne utilisation ! 🚀**
