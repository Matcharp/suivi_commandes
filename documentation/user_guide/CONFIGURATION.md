# Guide de Configuration

## Configuration PostgreSQL

### Fichier postgresql.conf

Localisation :
- **Windows** : `C:\Program Files\PostgreSQL\14\data\postgresql.conf`
- **Linux** : `/etc/postgresql/14/main/postgresql.conf`

Paramètres recommandés :
```ini
# Connexion
port = 8932
max_connections = 100

# Mémoire
shared_buffers = 256MB
effective_cache_size = 1GB
work_mem = 4MB

# Performances
random_page_cost = 1.1
effective_io_concurrency = 200

# Logs
logging_collector = on
log_directory = 'log'
log_filename = 'postgresql-%Y-%m-%d.log'
log_statement = 'all'  # Pour debug uniquement
```

### Fichier pg_hba.conf

Localisation :
- **Windows** : `C:\Program Files\PostgreSQL\14\data\pg_hba.conf`
- **Linux** : `/etc/postgresql/14/main/pg_hba.conf`

Configuration :
```
# TYPE  DATABASE        USER            ADDRESS                 METHOD
host    suivi_commande  postgres        127.0.0.1/32            md5
host    suivi_commande  postgres        ::1/128                 md5
```

**Après modification** :
```bash
# Linux
sudo systemctl restart postgresql

# Windows
net stop postgresql-x64-14
net start postgresql-x64-14
```

---

## Configuration n8n

### Variables d'Environnement

Créer un fichier `.env` à la racine :
```env
# Port
N8N_PORT=5678
N8N_HOST=localhost
N8N_PROTOCOL=http

# Base de données n8n (optionnel, pour persistance)
DB_TYPE=postgresdb
DB_POSTGRESDB_HOST=localhost
DB_POSTGRESDB_PORT=8932
DB_POSTGRESDB_DATABASE=n8n
DB_POSTGRESDB_USER=postgres
DB_POSTGRESDB_PASSWORD=admin

# Sécurité
N8N_BASIC_AUTH_ACTIVE=true
N8N_BASIC_AUTH_USER=admin
N8N_BASIC_AUTH_PASSWORD=votre_mot_de_passe

# Timezone
GENERIC_TIMEZONE=Europe/Paris

# Logs
N8N_LOG_LEVEL=info
N8N_LOG_OUTPUT=console,file
N8N_LOG_FILE_LOCATION=/var/log/n8n/

# Exécutions
EXECUTIONS_DATA_SAVE_ON_SUCCESS=all
EXECUTIONS_DATA_SAVE_ON_ERROR=all
EXECUTIONS_DATA_PRUNE=true
EXECUTIONS_DATA_MAX_AGE=168  # 7 jours
```

### Credentials n8n

#### Gmail OAuth2

1. Dans n8n, aller dans **Credentials**
2. Cliquer **Add Credential** → **Gmail OAuth2**
3. Configurer :
   - **Client ID** : Depuis Google Cloud Console
   - **Client Secret** : Depuis Google Cloud Console
   - **Scopes** :
     - `https://www.googleapis.com/auth/gmail.readonly`
     - `https://www.googleapis.com/auth/gmail.modify`

4. Cliquer **Connect** et autoriser

#### PostgreSQL

1. Dans n8n, aller dans **Credentials**
2. Cliquer **Add Credential** → **Postgres**
3. Configurer :
   - **Host** : localhost
   - **Port** : 8932
   - **Database** : suivi_commande
   - **User** : postgres
   - **Password** : admin
   - **SSL** : Disabled

---

## Configuration Gmail API

### 1. Créer un Projet Google Cloud

1. Aller sur https://console.cloud.google.com/
2. Cliquer **Nouveau Projet**
3. Nom : "Suivi Commandes"
4. Créer

### 2. Activer Gmail API

1. Dans le projet, aller dans **APIs & Services** → **Library**
2. Rechercher "Gmail API"
3. Cliquer **Activer**

### 3. Configurer l'Écran de Consentement OAuth

1. **APIs & Services** → **OAuth consent screen**
2. Type : **Interne** (si G Suite) ou **Externe**
3. Nom de l'application : "Suivi Commandes"
4. Email d'assistance : votre.email@entreprise.com
5. Scopes :
   - `https://www.googleapis.com/auth/gmail.readonly`
   - `https://www.googleapis.com/auth/gmail.modify`
6. Sauvegarder

### 4. Créer des Credentials OAuth 2.0

1. **APIs & Services** → **Credentials**
2. **Créer des identifiants** → **ID client OAuth 2.0**
3. Type d'application : **Application Web**
4. Nom : "n8n Gmail"
5. URI de redirection autorisés :
   - `http://localhost:5678/rest/oauth2-credential/callback`
6. Créer
7. **Télécharger le JSON**

### 5. Configurer dans n8n

Utiliser le Client ID et Client Secret téléchargés.

---

## Configuration Python

### Fichier requirements.txt

```txt
psycopg2-binary==2.9.9
pdfplumber==0.10.3
pytesseract==0.3.10
Pillow==10.1.0
opencv-python==4.8.1.78
pandas==2.1.3
python-dateutil==2.8.2
```

### Configuration Tesseract

#### Windows

Créer un fichier `python_scripts/config.py` :
```python
import os

# Chemin Tesseract
TESSERACT_PATH = r'C:\Program Files\Tesseract-OCR\tesseract.exe'

# Vérifier l'existence
if not os.path.exists(TESSERACT_PATH):
    raise FileNotFoundError(f"Tesseract non trouvé : {TESSERACT_PATH}")

# Configuration pytesseract
import pytesseract
pytesseract.pytesseract.tesseract_cmd = TESSERACT_PATH
```

#### Linux

```python
import pytesseract

# Sur Linux, tesseract est dans le PATH
# Pas de configuration nécessaire

# Vérifier
print(pytesseract.get_tesseract_version())
```

---

## Configuration des Templates Python

### Structure d'un Template

Fichier : `python_scripts/src/templates/template_fournisseur.py`

```python
"""
Template d'extraction pour Fournisseur XYZ
"""

def extract_bl(pdf_path):
    """
    Extrait les données d'un bon de livraison

    Args:
        pdf_path: Chemin vers le PDF

    Returns:
        dict: Données extraites
    """
    import pdfplumber

    with pdfplumber.open(pdf_path) as pdf:
        page = pdf.pages[0]
        text = page.extract_text()

        # Extraction spécifique au fournisseur
        data = {
            'delivery_number': extract_delivery_number(text),
            'delivery_date': extract_date(text),
            'items': extract_items(page)
        }

    return data

def extract_delivery_number(text):
    """Extraire le numéro de BL"""
    import re
    match = re.search(r'BL[- ]?(\d+)', text)
    return match.group(1) if match else None

def extract_date(text):
    """Extraire la date"""
    import re
    from datetime import datetime

    match = re.search(r'(\d{2})/(\d{2})/(\d{4})', text)
    if match:
        day, month, year = match.groups()
        return f"{year}-{month}-{day}"
    return None

def extract_items(page):
    """Extraire les lignes de produits"""
    table = page.extract_table()
    items = []

    for row in table[1:]:  # Skip header
        if row[0]:  # Si référence produit
            items.append({
                'product_ref': row[0],
                'description': row[1],
                'quantity': float(row[2]),
                'unit_price': float(row[3]),
                'total': float(row[4])
            })

    return items
```

### Enregistrer le Template

Modifier `python_wrapper/run_bl_extraction.py` :

```python
# Import des templates
from src.templates.template_fournisseur import extract_bl as extract_fournisseur

# Mapping fournisseurs
TEMPLATES = {
    1: extract_fournisseur,
    # 2: extract_autre_fournisseur,
}

def main(pdf_path, supplier_id):
    template_func = TEMPLATES.get(supplier_id)
    if not template_func:
        raise ValueError(f"Pas de template pour fournisseur {supplier_id}")

    data = template_func(pdf_path)
    print(json.dumps(data))
```

---

## Configuration des Workflows n8n

### Workflow 01 : Email Processing

#### Trigger Gmail

- **Type** : Gmail Trigger
- **Event** : Message Received
- **Filters** :
  - Sender : `fournisseur@example.com`
  - Has Attachment : Yes

#### Paramètres Avancés

- **Polling Interval** : 5 minutes
- **Mark as Read** : Yes
- **Download Attachments** : Yes

### Workflow 02 : BL Extraction

#### Execute Command Node

```javascript
// Code JavaScript dans n8n
const attachment_id = $json.attachment_id;
const supplier_id = $json.supplier_id;
const file_path = $json.file_path;

// Commande Python
const command = `python python_wrapper/run_bl_extraction.py "${file_path}" ${supplier_id}`;

return {
  command: command,
  attachment_id: attachment_id
};
```

---

## Configuration des Logs

### PostgreSQL Logs

Activer les logs détaillés (temporairement pour debug) :
```sql
ALTER SYSTEM SET log_statement = 'all';
ALTER SYSTEM SET log_min_duration_statement = 0;
SELECT pg_reload_conf();
```

Désactiver après debug :
```sql
ALTER SYSTEM SET log_statement = 'none';
ALTER SYSTEM SET log_min_duration_statement = -1;
SELECT pg_reload_conf();
```

### n8n Logs

Localisation :
- **Windows** : `%USERPROFILE%\.n8n\logs\`
- **Linux** : `~/.n8n/logs/`

Configuration du niveau de log :
```bash
export N8N_LOG_LEVEL=debug  # debug, info, warn, error
```

---

## Configuration Avancée

### Optimisation PostgreSQL

Pour de gros volumes de données :
```sql
-- Augmenter les buffers
ALTER SYSTEM SET shared_buffers = '512MB';
ALTER SYSTEM SET effective_cache_size = '2GB';
ALTER SYSTEM SET maintenance_work_mem = '128MB';

-- Optimiser les écritures
ALTER SYSTEM SET checkpoint_completion_target = 0.9;
ALTER SYSTEM SET wal_buffers = '16MB';

-- Redémarrer PostgreSQL
SELECT pg_reload_conf();
```

### Parallélisation n8n

Dans les workflows, configurer :
- **Execution Mode** : Main
- **Max Execution Time** : 3600 (1 heure)
- **Concurrent Executions** : 10

### Alertes Email

Configurer un nœud Email dans n8n pour les erreurs :

```javascript
// Conditions d'alerte
if ($json.processing_status === 'ERROR') {
  return {
    to: 'admin@entreprise.com',
    subject: `Erreur extraction : ${$json.filename}`,
    body: `Erreur lors du traitement de ${$json.filename}\n\nMessage : ${$json.error_message}`
  };
}
```

---

## Checklist de Configuration

- [ ] PostgreSQL configuré et accessible sur port 8932
- [ ] Base `suivi_commande` créée
- [ ] Tous les scripts SQL exécutés
- [ ] Python 3.9+ installé
- [ ] Packages Python installés
- [ ] Tesseract OCR installé et configuré
- [ ] n8n installé
- [ ] Gmail API configurée
- [ ] Credentials n8n configurés (Gmail + PostgreSQL)
- [ ] Workflows n8n importés et actifs
- [ ] Au moins un template Python créé
- [ ] Test end-to-end réussi

---

## Support

Pour toute question de configuration :
- Consultez la [FAQ](FAQ.md)
- Consultez le [Guide de Dépannage](TROUBLESHOOTING.md)
