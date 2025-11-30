# n8n Workflows - Suivi Commandes

Automatisation complète du processus de suivi des commandes via n8n.

## 📋 Vue d'ensemble

Ce dossier contient les workflows n8n pour :
- ✅ Récupération automatique des emails Gmail
- ✅ Classification intelligente des emails
- ✅ Extraction des pièces jointes
- ✅ Stockage dans PostgreSQL
- ✅ Déclenchement des extractions PDF
- ✅ Notifications et rapports

## 📁 Structure

```
n8n_workflows/
├── workflows/
│   └── 01_email_processing.json       # Workflow principal
├── node_code/
│   ├── extract_metadata.js            # Extraction métadonnées
│   ├── classification.js              # Classification emails
│   ├── merge_supplier.js              # Fusion données fournisseur
│   ├── prep_attachment.js             # Préparation pièces jointes
│   └── validate_extraction.js         # Validation extractions
├── credentials/
│   ├── gmail_oauth2.json.example      # Template Gmail
│   └── postgresql.json.example        # Template PostgreSQL
├── README.md                           # Ce fichier
└── INSTALL.md                          # Guide installation n8n
```

## 🚀 Prérequis

Avant d'importer les workflows, assurez-vous d'avoir :

1. ✅ **n8n installé** (voir [INSTALL.md](INSTALL.md))
2. ✅ **PostgreSQL opérationnel** (Partie 1 du projet)
3. ✅ **Scripts Python** installés (Partie 2 du projet)
4. ✅ **Compte Gmail** avec accès API

## 📥 Import du Workflow

### Étape 1 : Configurer les Credentials

#### A. Gmail OAuth2

1. Allez dans **Settings > Credentials > New Credential**
2. Sélectionnez **Gmail OAuth2**
3. Suivez les instructions dans `credentials/gmail_oauth2.json.example`
4. Nommez le credential : `Gmail - Suivi Commandes`

**Configuration Google Cloud Console :**

```bash
# 1. Créer un projet Google Cloud
https://console.cloud.google.com/

# 2. Activer Gmail API
APIs & Services > Library > Gmail API > Enable

# 3. Créer OAuth 2.0 Client ID
APIs & Services > Credentials > Create Credentials > OAuth 2.0 Client ID

# Configuration :
Application type: Web application
Name: n8n Gmail Integration
Authorized redirect URIs: http://localhost:5678/rest/oauth2-credential/callback

# 4. Copier Client ID et Client Secret
```

**Dans n8n :**

```
Client ID: [VOTRE_CLIENT_ID].apps.googleusercontent.com
Client Secret: [VOTRE_CLIENT_SECRET]
Scopes: https://www.googleapis.com/auth/gmail.readonly
```

Cliquez sur **Connect My Account** et autorisez l'accès.

#### B. PostgreSQL

1. Allez dans **Settings > Credentials > New Credential**
2. Sélectionnez **Postgres**
3. Remplissez les informations :

```
Host: localhost
Port: 8932
Database: suivi_commande
User: postgres
Password: admin
SSL Mode: disable
```

4. Nommez le credential : `PostgreSQL - Suivi Commandes`
5. Cliquez sur **Test Connection** pour vérifier
6. Sauvegardez

### Étape 2 : Importer le Workflow Principal

#### Méthode 1 : Import via l'interface n8n

1. Ouvrez n8n (http://localhost:5678)
2. Cliquez sur **Add Workflow** > **Import from File**
3. Sélectionnez `workflows/01_email_processing.json`
4. Le workflow s'ouvre automatiquement

#### Méthode 2 : Import par copier-coller

1. Ouvrez `workflows/01_email_processing.json` dans un éditeur de texte
2. Copiez tout le contenu
3. Dans n8n, cliquez sur **Add Workflow** > **Import from URL or Paste JSON**
4. Collez le JSON
5. Cliquez sur **Import**

### Étape 3 : Configurer les Credentials dans le Workflow

Après import, vous devez assigner les credentials aux nodes :

1. **Node "Gmail - Fetch Emails"** :
   - Cliquez sur le node
   - Dans le panneau de droite, section **Credential for Gmail OAuth2**
   - Sélectionnez `Gmail - Suivi Commandes`

2. **Node "PostgreSQL - Get Suppliers"** :
   - Cliquez sur le node
   - Section **Credential for Postgres**
   - Sélectionnez `PostgreSQL - Suivi Commandes`

3. **Node "PostgreSQL - Insert Email Messages"** :
   - Même procédure

4. **Node "PostgreSQL - Insert Attachment"** :
   - Même procédure

### Étape 4 : Vérifier les Chemins de Fichiers

Le workflow sauvegarde les pièces jointes dans :

```
/mnt/user-data/uploads/email_attachments/{email_id}/{filename}
```

**⚠️ IMPORTANT :** Ajustez ce chemin selon votre environnement :

- **Windows** : `C:/Users/YourUser/suivi_commandes/uploads/email_attachments`
- **Linux** : `/home/user/suivi_commandes/uploads/email_attachments`
- **Docker** : `/data/uploads/email_attachments`

**Pour modifier :**

1. Ouvrez le node **"Code - Prep Attachment Data"**
2. Modifiez la ligne :
   ```javascript
   const storagePath = `/VOTRE/CHEMIN/email_attachments/${emailId}/${safeFilename}`;
   ```
3. Sauvegardez

**Créez le dossier :**

```bash
# Windows (PowerShell)
New-Item -ItemType Directory -Path "C:\Users\YourUser\suivi_commandes\uploads\email_attachments" -Force

# Linux/Mac
mkdir -p /home/user/suivi_commandes/uploads/email_attachments
```

### Étape 5 : Activer le Workflow

1. Sauvegardez le workflow : **Ctrl+S** ou bouton **Save**
2. Activez le workflow : Toggle **Inactive/Active** en haut à droite
3. Le workflow s'exécutera automatiquement toutes les 5 minutes

## 🧪 Tester le Workflow

### Test Manuel (Recommandé pour premier test)

1. Cliquez sur le node **"Timer Trigger - Every 5 min"**
2. Cliquez sur **Execute Node** (icône de lecture)
3. Le workflow s'exécute immédiatement
4. Observez la progression dans chaque node

### Vérifier les Résultats

#### Dans n8n

- Chaque node devient vert ✅ s'il s'exécute correctement
- Cliquez sur un node pour voir les données traitées
- Le node **"Notification - Summary"** affiche un résumé

#### Dans PostgreSQL

```sql
-- Vérifier les emails insérés
SELECT
  email_id,
  sender_email,
  subject,
  email_type,
  received_at
FROM email_message
ORDER BY received_at DESC
LIMIT 10;

-- Vérifier les pièces jointes
SELECT
  attachment_id,
  email_id,
  filename,
  document_type,
  processing_status,
  created_at
FROM email_attachment
ORDER BY created_at DESC
LIMIT 10;
```

#### Sur le Disque

```bash
# Vérifier que les fichiers sont sauvegardés
ls -la /VOTRE/CHEMIN/email_attachments/
```

## 🔧 Configuration Avancée

### Modifier la Fréquence d'Exécution

Par défaut : **toutes les 5 minutes**

**Pour modifier :**

1. Cliquez sur **"Timer Trigger - Every 5 min"**
2. Changez `minutesInterval` de `5` à la valeur souhaitée
3. Ou utilisez un cron expression pour plus de contrôle

**Exemples :**

```javascript
// Toutes les heures
{ "field": "hours", "hoursInterval": 1 }

// Tous les jours à 9h
Cron: 0 9 * * *

// Toutes les 30 minutes
{ "field": "minutes", "minutesInterval": 30 }
```

### Modifier les Filtres d'Emails

Par défaut, le workflow récupère les emails de :
- bruneau.fr
- officedepot.fr
- henryschein.fr
- gacd.fr
- sopro.fr
- dentaltix.com

**Pour ajouter/modifier des domaines :**

1. **Node "Gmail - Fetch Emails"**
   - Modifiez le paramètre `Search` (q) :
   ```
   from:(bruneau.fr OR officedepot.fr OR nouveaufournisseur.com) newer_than:1d
   ```

2. **Node "Filter - Emails Fournisseurs"**
   - Ajoutez le domaine dans la regex :
   ```javascript
   @(bruneau\.fr|officedepot\.fr|nouveaufournisseur\.com)
   ```

### Limiter le Nombre d'Emails

Par défaut : **50 emails max** par exécution

**Pour modifier :**

1. Node **"Gmail - Fetch Emails"**
2. Changez `Limit` de `50` à votre valeur

**⚠️ Attention :** Un nombre trop élevé peut ralentir n8n.

## 🐛 Dépannage

### Erreur : "Gmail authentication failed"

**Solution :**
1. Vérifiez que l'API Gmail est activée dans Google Cloud Console
2. Vérifiez que l'URI de redirection est correcte
3. Reconnectez le credential Gmail dans n8n

### Erreur : "PostgreSQL connection failed"

**Solution :**
1. Vérifiez que PostgreSQL est démarré :
   ```bash
   docker-compose ps
   ```
2. Testez la connexion :
   ```bash
   psql -h localhost -p 8932 -U postgres -d suivi_commande
   ```
3. Vérifiez le firewall (port 8932)

### Erreur : "Cannot write file"

**Solution :**
1. Vérifiez que le dossier existe
2. Vérifiez les permissions :
   ```bash
   chmod -R 755 /VOTRE/CHEMIN/email_attachments/
   ```
3. Vérifiez l'espace disque disponible

### Aucun Email Récupéré

**Vérifications :**
1. Vérifiez que vous avez des emails des fournisseurs dans Gmail
2. Vérifiez la requête de recherche (newer_than:1d)
3. Testez manuellement dans Gmail avec la même requête
4. Vérifiez les logs n8n

### Node "Code" en Erreur

**Solution :**
1. Cliquez sur le node en erreur
2. Regardez le message d'erreur
3. Vérifiez que tous les nodes précédents ont bien des données
4. Consultez les fichiers `.js` dans `node_code/` pour débugger

## 📊 Monitoring

### Voir l'Historique des Exécutions

1. Dans n8n, cliquez sur **Executions** (menu latéral)
2. Vous voyez toutes les exécutions passées
3. Cliquez sur une exécution pour voir les détails

### Notifications en Cas d'Erreur

Pour recevoir des notifications en cas d'erreur :

1. Ajoutez un node **Error Trigger** au workflow
2. Connectez-le à un node **Send Email** ou **Slack**
3. Configurez le message d'alerte

**Exemple :**

```json
{
  "subject": "❌ Erreur workflow Email Processing",
  "message": "Le workflow a échoué à {{ $now.format('DD/MM/YYYY HH:mm') }}\n\nErreur: {{ $json.error.message }}"
}
```

## 🔒 Sécurité

### Bonnes Pratiques

1. **Credentials** :
   - Ne commitez JAMAIS les credentials
   - Utilisez des mots de passe forts
   - Activez 2FA sur votre compte Google

2. **PostgreSQL** :
   - Changez le mot de passe par défaut en production
   - Créez un utilisateur dédié avec permissions limitées
   - N'exposez pas PostgreSQL sur Internet

3. **Fichiers** :
   - Les pièces jointes peuvent contenir des virus
   - Scannez les fichiers si nécessaire
   - Limitez l'accès au dossier de stockage

4. **n8n** :
   - Activez l'authentification
   - Utilisez HTTPS en production
   - Mettez à jour régulièrement

## 📚 Ressources

- [Documentation n8n](https://docs.n8n.io/)
- [Gmail API Documentation](https://developers.google.com/gmail/api)
- [PostgreSQL Documentation](https://www.postgresql.org/docs/)
- [Guide d'installation n8n](INSTALL.md)

## 🆘 Support

En cas de problème :

1. Consultez les logs n8n
2. Vérifiez la documentation
3. Testez chaque node individuellement
4. Vérifiez les credentials

## 📝 Notes de Version

**Version 1.0** (2025-11-30)
- ✅ Workflow principal email processing
- ✅ Classification automatique
- ✅ Extraction pièces jointes
- ✅ Intégration PostgreSQL
- ✅ Routage par type de document

**À venir dans les prochaines parties :**
- Workflow extraction BL
- Workflow extraction factures
- Workflow rapprochements
- Workflow suivi paiements
- Rapport quotidien automatique
