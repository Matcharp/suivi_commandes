# Installation n8n - Guide Complet

Guide d'installation de n8n pour le projet Suivi Commandes.

## 📋 Vue d'ensemble

n8n est un outil d'automatisation workflow qui permet de connecter différents services et applications.

**Ce guide couvre :**
- ✅ Installation sur Windows
- ✅ Installation sur Linux
- ✅ Installation via Docker
- ✅ Installation via npm
- ✅ Configuration initiale
- ✅ Dépannage

## 🎯 Prérequis

### Système Requis

- **OS** : Windows 10+, Linux, macOS
- **RAM** : 2 GB minimum (4 GB recommandé)
- **Disque** : 1 GB d'espace libre
- **Node.js** : Version 18.x ou 20.x (pour installation npm)
- **Docker** : Version 20+ (pour installation Docker)

## 🐳 Méthode 1 : Installation via Docker (Recommandé)

**Avantages :**
- ✅ Installation rapide
- ✅ Isolation complète
- ✅ Facile à mettre à jour
- ✅ Fonctionne sur tous les OS

### Windows

#### 1. Installer Docker Desktop

```powershell
# Télécharger Docker Desktop
# https://www.docker.com/products/docker-desktop/

# Ou via Chocolatey
choco install docker-desktop
```

**Configuration Docker Desktop :**
1. Lancez Docker Desktop
2. Acceptez les termes
3. Activez WSL 2 si demandé
4. Redémarrez si nécessaire

#### 2. Vérifier l'installation

```powershell
docker --version
# Doit afficher : Docker version 20.x ou supérieur
```

#### 3. Lancer n8n

**Option A : Commande simple**

```powershell
docker run -it --rm `
  --name n8n `
  -p 5678:5678 `
  -v ${PWD}/n8n_data:/home/node/.n8n `
  n8nio/n8n
```

**Option B : Avec persistence et configuration**

```powershell
# Créer le dossier de données
New-Item -ItemType Directory -Path "C:\Users\$env:USERNAME\n8n_data" -Force

# Lancer n8n avec configuration
docker run -d `
  --name n8n `
  --restart unless-stopped `
  -p 5678:5678 `
  -e N8N_BASIC_AUTH_ACTIVE=true `
  -e N8N_BASIC_AUTH_USER=admin `
  -e N8N_BASIC_AUTH_PASSWORD=admin123 `
  -e GENERIC_TIMEZONE=Europe/Paris `
  -e TZ=Europe/Paris `
  -v "C:\Users\$env:USERNAME\n8n_data:/home/node/.n8n" `
  n8nio/n8n
```

**Option C : Docker Compose (Recommandé)**

Créez le fichier `docker-compose.yml` dans `C:\Users\YourUser\n8n\` :

```yaml
version: '3.8'

services:
  n8n:
    image: n8nio/n8n:latest
    container_name: n8n
    restart: unless-stopped
    ports:
      - "5678:5678"
    environment:
      - N8N_BASIC_AUTH_ACTIVE=true
      - N8N_BASIC_AUTH_USER=admin
      - N8N_BASIC_AUTH_PASSWORD=admin123
      - GENERIC_TIMEZONE=Europe/Paris
      - TZ=Europe/Paris
      - N8N_LOG_LEVEL=info
      - N8N_LOG_OUTPUT=console,file
      - N8N_SECURE_COOKIE=false
      - WEBHOOK_URL=http://localhost:5678/
    volumes:
      - ./n8n_data:/home/node/.n8n
      - ./uploads:/mnt/user-data/uploads
    networks:
      - suivi_commandes_network

networks:
  suivi_commandes_network:
    external: true
    name: suivi_commandes_network
```

**Lancer avec Docker Compose :**

```powershell
# Naviguer vers le dossier
cd C:\Users\YourUser\n8n

# Lancer n8n
docker-compose up -d

# Voir les logs
docker-compose logs -f n8n
```

### Linux

#### 1. Installer Docker

**Ubuntu/Debian :**

```bash
# Mettre à jour
sudo apt update

# Installer Docker
sudo apt install -y docker.io docker-compose

# Démarrer Docker
sudo systemctl start docker
sudo systemctl enable docker

# Ajouter l'utilisateur au groupe docker
sudo usermod -aG docker $USER

# Se reconnecter pour appliquer les changements
newgrp docker
```

**CentOS/RHEL :**

```bash
sudo yum install -y docker docker-compose
sudo systemctl start docker
sudo systemctl enable docker
sudo usermod -aG docker $USER
newgrp docker
```

#### 2. Lancer n8n

**Option A : Commande simple**

```bash
docker run -it --rm \
  --name n8n \
  -p 5678:5678 \
  -v ~/.n8n:/home/node/.n8n \
  n8nio/n8n
```

**Option B : Docker Compose (Recommandé)**

Créez `docker-compose.yml` :

```yaml
version: '3.8'

services:
  n8n:
    image: n8nio/n8n:latest
    container_name: n8n
    restart: unless-stopped
    ports:
      - "5678:5678"
    environment:
      - N8N_BASIC_AUTH_ACTIVE=true
      - N8N_BASIC_AUTH_USER=admin
      - N8N_BASIC_AUTH_PASSWORD=admin123
      - GENERIC_TIMEZONE=Europe/Paris
      - TZ=Europe/Paris
    volumes:
      - ~/.n8n:/home/node/.n8n
      - ~/suivi_commandes/uploads:/mnt/user-data/uploads
    networks:
      - suivi_commandes_network

networks:
  suivi_commandes_network:
    external: true
```

```bash
# Créer le réseau si pas déjà fait
docker network create suivi_commandes_network

# Lancer n8n
docker-compose up -d

# Voir les logs
docker-compose logs -f n8n
```

## 📦 Méthode 2 : Installation via npm

**Avantages :**
- Plus de contrôle
- Pas besoin de Docker
- Installation native

**Inconvénients :**
- Nécessite Node.js
- Gestion des dépendances manuelle

### Windows

#### 1. Installer Node.js

```powershell
# Télécharger depuis https://nodejs.org/
# Ou via Chocolatey
choco install nodejs-lts

# Vérifier
node --version
npm --version
```

#### 2. Installer n8n globalement

```powershell
# Installer n8n
npm install -g n8n

# Vérifier l'installation
n8n --version
```

#### 3. Lancer n8n

```powershell
# Lancer n8n
n8n start

# Ou avec configuration
$env:N8N_BASIC_AUTH_ACTIVE="true"
$env:N8N_BASIC_AUTH_USER="admin"
$env:N8N_BASIC_AUTH_PASSWORD="admin123"
n8n start
```

#### 4. Créer un Service Windows (Optionnel)

Utilisez **NSSM** (Non-Sucking Service Manager) :

```powershell
# Installer NSSM
choco install nssm

# Créer le service
nssm install n8n "C:\Program Files\nodejs\n8n.cmd" start
nssm set n8n AppDirectory "C:\Users\$env:USERNAME\.n8n"
nssm set n8n AppEnvironmentExtra N8N_BASIC_AUTH_ACTIVE=true N8N_BASIC_AUTH_USER=admin N8N_BASIC_AUTH_PASSWORD=admin123

# Démarrer le service
nssm start n8n
```

### Linux

#### 1. Installer Node.js

**Ubuntu/Debian :**

```bash
# Via NodeSource
curl -fsSL https://deb.nodesource.com/setup_20.x | sudo -E bash -
sudo apt install -y nodejs

# Vérifier
node --version
npm --version
```

**CentOS/RHEL :**

```bash
curl -fsSL https://rpm.nodesource.com/setup_20.x | sudo bash -
sudo yum install -y nodejs
```

#### 2. Installer n8n

```bash
# Installer globalement
sudo npm install -g n8n

# Vérifier
n8n --version
```

#### 3. Lancer n8n

```bash
# Lancer
n8n start

# Ou avec configuration
export N8N_BASIC_AUTH_ACTIVE=true
export N8N_BASIC_AUTH_USER=admin
export N8N_BASIC_AUTH_PASSWORD=admin123
n8n start
```

#### 4. Créer un Service systemd (Recommandé)

Créez `/etc/systemd/system/n8n.service` :

```ini
[Unit]
Description=n8n - Workflow Automation
After=network.target

[Service]
Type=simple
User=YOUR_USER
WorkingDirectory=/home/YOUR_USER/.n8n
Environment="N8N_BASIC_AUTH_ACTIVE=true"
Environment="N8N_BASIC_AUTH_USER=admin"
Environment="N8N_BASIC_AUTH_PASSWORD=admin123"
Environment="GENERIC_TIMEZONE=Europe/Paris"
Environment="TZ=Europe/Paris"
ExecStart=/usr/bin/n8n start
Restart=on-failure
RestartSec=10

[Install]
WantedBy=multi-user.target
```

**Activer le service :**

```bash
# Recharger systemd
sudo systemctl daemon-reload

# Activer au démarrage
sudo systemctl enable n8n

# Démarrer
sudo systemctl start n8n

# Vérifier le status
sudo systemctl status n8n

# Voir les logs
sudo journalctl -u n8n -f
```

## 🔧 Configuration Initiale

### 1. Accéder à n8n

Ouvrez votre navigateur et allez sur :

```
http://localhost:5678
```

### 2. Premier Lancement

**Si authentification activée :**
- Username : `admin`
- Password : `admin123`

**Si pas d'authentification :**
- Accès direct à l'interface

### 3. Configuration Recommandée

#### Variables d'Environnement

Créez un fichier `.env` dans le dossier n8n :

```bash
# Authentification
N8N_BASIC_AUTH_ACTIVE=true
N8N_BASIC_AUTH_USER=admin
N8N_BASIC_AUTH_PASSWORD=VotreMotDePasseSecurise123!

# Timezone
GENERIC_TIMEZONE=Europe/Paris
TZ=Europe/Paris

# Webhook URL
WEBHOOK_URL=http://localhost:5678/

# Logs
N8N_LOG_LEVEL=info
N8N_LOG_OUTPUT=console,file

# Sécurité
N8N_SECURE_COOKIE=false

# Stockage (optionnel)
N8N_USER_FOLDER=/home/user/.n8n
```

**Charger les variables :**

```bash
# Windows (PowerShell)
Get-Content .env | ForEach-Object {
    if ($_ -match '^([^=]+)=(.*)$') {
        [System.Environment]::SetEnvironmentVariable($matches[1], $matches[2], "User")
    }
}

# Linux
export $(cat .env | xargs)
```

### 4. Créer les Dossiers Nécessaires

```bash
# Windows
New-Item -ItemType Directory -Path "C:\Users\$env:USERNAME\.n8n" -Force
New-Item -ItemType Directory -Path "C:\Users\$env:USERNAME\suivi_commandes\uploads\email_attachments" -Force

# Linux
mkdir -p ~/.n8n
mkdir -p ~/suivi_commandes/uploads/email_attachments
chmod -R 755 ~/suivi_commandes/uploads
```

## 🔄 Mise à Jour

### Docker

```bash
# Arrêter n8n
docker-compose down

# Mettre à jour l'image
docker-compose pull

# Redémarrer
docker-compose up -d
```

### npm

```bash
# Mettre à jour
npm update -g n8n

# Vérifier la version
n8n --version
```

## 🐛 Dépannage

### n8n ne démarre pas

**Vérifier les ports :**

```bash
# Windows
netstat -ano | findstr :5678

# Linux
netstat -tulpn | grep :5678
```

**Solution :** Changez le port dans `docker-compose.yml` ou via variable d'environnement :

```bash
export N8N_PORT=5679
```

### Erreur "Cannot connect to Docker daemon"

**Windows :**
- Vérifiez que Docker Desktop est lancé
- Redémarrez Docker Desktop

**Linux :**

```bash
sudo systemctl status docker
sudo systemctl start docker
```

### Interface n8n inaccessible

**Vérifications :**

1. **n8n est-il lancé ?**
   ```bash
   docker ps | grep n8n
   # ou
   ps aux | grep n8n
   ```

2. **Firewall bloque le port ?**
   ```bash
   # Windows
   netsh advfirewall firewall add rule name="n8n" dir=in action=allow protocol=TCP localport=5678

   # Linux (UFW)
   sudo ufw allow 5678/tcp
   ```

3. **Vérifier les logs :**
   ```bash
   # Docker
   docker logs n8n

   # npm / systemd
   journalctl -u n8n -f
   ```

### Erreur "Module not found"

**Solution :**

```bash
# npm
npm install -g n8n --force

# Docker : recréer le conteneur
docker-compose down
docker-compose up -d --force-recreate
```

### Problème de permissions (Linux)

```bash
# Corriger les permissions
sudo chown -R $USER:$USER ~/.n8n
chmod -R 755 ~/.n8n
```

## 🔒 Sécurité

### Production

**⚠️ IMPORTANT : En production, changez :**

1. **Mot de passe d'authentification**
2. **Activez HTTPS**
3. **Utilisez une base de données externe** (PostgreSQL)
4. **Configurez des sauvegardes**

**Configuration Production :**

```yaml
# docker-compose.yml
environment:
  - N8N_BASIC_AUTH_ACTIVE=true
  - N8N_BASIC_AUTH_USER=admin
  - N8N_BASIC_AUTH_PASSWORD=VotreMotDePasseTresFort!2025
  - N8N_PROTOCOL=https
  - N8N_HOST=votre-domaine.com
  - N8N_PORT=443
  - N8N_SECURE_COOKIE=true
  - DB_TYPE=postgresdb
  - DB_POSTGRESDB_HOST=localhost
  - DB_POSTGRESDB_PORT=5432
  - DB_POSTGRESDB_DATABASE=n8n
  - DB_POSTGRESDB_USER=n8n_user
  - DB_POSTGRESDB_PASSWORD=VotreMotDePasseDB!
```

### HTTPS avec Nginx

**Installer Nginx :**

```bash
# Ubuntu/Debian
sudo apt install nginx certbot python3-certbot-nginx
```

**Configuration Nginx** (`/etc/nginx/sites-available/n8n`) :

```nginx
server {
    listen 80;
    server_name votre-domaine.com;

    location / {
        proxy_pass http://localhost:5678;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host $host;
        proxy_cache_bypass $http_upgrade;
    }
}
```

**Activer HTTPS avec Let's Encrypt :**

```bash
sudo certbot --nginx -d votre-domaine.com
```

## 📚 Ressources

- [Documentation officielle n8n](https://docs.n8n.io/)
- [Forum communautaire](https://community.n8n.io/)
- [GitHub n8n](https://github.com/n8n-io/n8n)
- [Tutoriels vidéo](https://www.youtube.com/c/n8n-io)

## ✅ Checklist Post-Installation

- [ ] n8n accessible sur http://localhost:5678
- [ ] Authentification configurée
- [ ] Dossier de stockage créé
- [ ] Credentials Gmail configurés
- [ ] Credentials PostgreSQL configurés
- [ ] Workflow importé avec succès
- [ ] Test manuel réussi
- [ ] Service/conteneur configuré pour démarrage automatique

## 🎯 Prochaines Étapes

Une fois n8n installé et configuré :

1. Consultez [README.md](README.md) pour importer les workflows
2. Configurez les credentials Gmail et PostgreSQL
3. Importez le workflow principal
4. Testez le workflow
5. Activez le workflow pour exécution automatique

Bon workflow ! 🚀
