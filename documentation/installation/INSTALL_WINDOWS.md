# Guide d'Installation - Windows

## Prérequis

- Windows 10/11
- Droits administrateur
- Connexion Internet

## Étape 1 : Installation PostgreSQL

1. Télécharger PostgreSQL 14+ depuis https://www.postgresql.org/download/windows/
2. Installer avec les paramètres :
   - Port : `8932`
   - Mot de passe superuser : `admin`
   - Locale : `French, France`
3. Vérifier l'installation :
   ```cmd
   psql --version
   ```

## Étape 2 : Création de la Base

1. Ouvrir pgAdmin ou psql
2. Créer la base :
   ```sql
   CREATE DATABASE suivi_commande
   WITH ENCODING 'UTF8'
   LC_COLLATE = 'French_France.1252'
   LC_CTYPE = 'French_France.1252';
   ```
3. Exécuter les scripts SQL :
   ```cmd
   cd database
   psql -h localhost -p 8932 -U postgres -d suivi_commande -f 01_create_schema.sql
   psql -h localhost -p 8932 -U postgres -d suivi_commande -f 02_create_tables_reference.sql
   psql -h localhost -p 8932 -U postgres -d suivi_commande -f 03_create_tables_transactional.sql
   psql -h localhost -p 8932 -U postgres -d suivi_commande -f 04_create_tables_email.sql
   psql -h localhost -p 8932 -U postgres -d suivi_commande -f 05_create_views.sql
   psql -h localhost -p 8932 -U postgres -d suivi_commande -f 06_create_indexes.sql
   ```

**OU utiliser le script automatique** :
```cmd
cd database
for %f in (*.sql) do psql -h localhost -p 8932 -U postgres -d suivi_commande -f %f
```

## Étape 3 : Installation Python

1. Télécharger Python 3.9+ depuis https://www.python.org/
2. **IMPORTANT** : Cocher "Add Python to PATH"
3. Vérifier :
   ```cmd
   python --version
   pip --version
   ```
4. Installer les dépendances :
   ```cmd
   cd python_scripts
   pip install -r requirements.txt
   ```

## Étape 4 : Installation n8n

**Option A : Via npm (recommandé)**
```cmd
npm install -g n8n
```

**Option B : Via npx (sans installation)**
```cmd
npx n8n
```

## Étape 5 : Configuration n8n

1. Démarrer n8n :
   ```cmd
   n8n
   ```
2. Ouvrir http://localhost:5678
3. Créer un compte
4. Configurer les credentials :
   - Gmail OAuth2
   - PostgreSQL (host: localhost, port: 8932, db: suivi_commande)

## Étape 6 : Import des Workflows

1. Dans n8n, aller dans "Workflows"
2. Cliquer "Import from File"
3. Importer dans l'ordre :
   - `01_email_processing.json`
   - `02_bl_extraction.json`
   - `03_invoice_extraction.json`
   - `04_reconciliation.json`
   - `05_payment_tracking.json`

## Étape 7 : Configuration Gmail API

1. Aller sur https://console.cloud.google.com/
2. Créer un projet "Suivi Commandes"
3. Activer Gmail API
4. Créer des credentials OAuth 2.0
5. Ajouter les scopes :
   - `https://www.googleapis.com/auth/gmail.readonly`
   - `https://www.googleapis.com/auth/gmail.modify`
6. Télécharger le fichier JSON
7. Dans n8n, configurer Gmail OAuth2 avec ces credentials

## Étape 8 : Test du Système

1. Activer le workflow `01_email_processing`
2. Envoyer un email de test avec un PDF
3. Vérifier dans PostgreSQL :
   ```sql
   SELECT * FROM email_message ORDER BY received_at DESC LIMIT 5;
   SELECT * FROM email_attachment ORDER BY created_at DESC LIMIT 5;
   ```

## Résolution de Problèmes

### n8n ne démarre pas
- Vérifier Node.js installé : `node --version`
- Vérifier port 5678 libre : `netstat -ano | findstr :5678`
- Si port occupé : `taskkill /F /PID <PID>`

### PostgreSQL refuse la connexion
- Vérifier service démarré : Services Windows
- Vérifier port 8932 : `netstat -ano | findstr :8932`
- Vérifier pg_hba.conf (autoriser localhost)
- Éditer `C:\Program Files\PostgreSQL\14\data\pg_hba.conf` :
  ```
  host    all             all             127.0.0.1/32            md5
  ```

### Python scripts ne s'exécutent pas
- Vérifier PATH : `echo %PATH%`
- Tester manuellement : `python python_wrapper/run_bl_extraction.py --help`
- Réinstaller dépendances : `pip install -r python_scripts/requirements.txt --force-reinstall`

### Erreur "psycopg2 not found"
```cmd
pip install psycopg2-binary
```

### Erreur "tesseract not found"
1. Télécharger Tesseract : https://github.com/UB-Mannheim/tesseract/wiki
2. Installer dans `C:\Program Files\Tesseract-OCR`
3. Ajouter au PATH système
4. Redémarrer l'invite de commandes

## Prochaines Étapes

1. Consulter le [Manuel Utilisateur](../user_guide/USER_MANUAL.md)
2. Configurer les fournisseurs dans la base
3. Importer les produits existants
4. Paramétrer les alertes email

## Support

Pour toute question :
- Consultez la [FAQ](../user_guide/FAQ.md)
- Consultez le [Guide de Dépannage](../user_guide/TROUBLESHOOTING.md)
