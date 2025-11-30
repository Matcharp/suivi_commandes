# Guide d'Installation - Linux

## Prérequis

- Ubuntu 20.04+ / Debian 11+ / CentOS 8+
- Droits sudo
- Connexion Internet

## Étape 1 : Installation PostgreSQL

### Ubuntu/Debian
```bash
sudo apt update
sudo apt install postgresql postgresql-contrib
```

### CentOS/RHEL
```bash
sudo dnf install postgresql-server postgresql-contrib
sudo postgresql-setup --initdb
```

### Configuration
1. Modifier le port (optionnel) :
   ```bash
   sudo nano /etc/postgresql/14/main/postgresql.conf
   ```
   Changer : `port = 8932`

2. Configurer l'accès :
   ```bash
   sudo nano /etc/postgresql/14/main/pg_hba.conf
   ```
   Ajouter :
   ```
   host    all             all             127.0.0.1/32            md5
   ```

3. Redémarrer :
   ```bash
   sudo systemctl restart postgresql
   sudo systemctl enable postgresql
   ```

4. Définir le mot de passe postgres :
   ```bash
   sudo -u postgres psql
   ALTER USER postgres PASSWORD 'admin';
   \q
   ```

## Étape 2 : Création de la Base

```bash
sudo -u postgres psql
CREATE DATABASE suivi_commande
WITH ENCODING 'UTF8'
LC_COLLATE = 'fr_FR.UTF-8'
LC_CTYPE = 'fr_FR.UTF-8';
\q
```

Exécuter les scripts SQL :
```bash
cd database
for file in *.sql; do
    PGPASSWORD=admin psql -h localhost -p 8932 -U postgres -d suivi_commande -f "$file"
done
```

## Étape 3 : Installation Python

### Ubuntu/Debian
```bash
sudo apt install python3 python3-pip python3-venv
```

### CentOS/RHEL
```bash
sudo dnf install python3 python3-pip
```

### Installation des dépendances
```bash
cd python_scripts
python3 -m venv venv
source venv/bin/activate
pip install -r requirements.txt
```

## Étape 4 : Installation Tesseract OCR

### Ubuntu/Debian
```bash
sudo apt install tesseract-ocr tesseract-ocr-fra
```

### CentOS/RHEL
```bash
sudo dnf install tesseract tesseract-langpack-fra
```

Vérifier :
```bash
tesseract --version
tesseract --list-langs
```

## Étape 5 : Installation Node.js et n8n

### Ubuntu/Debian
```bash
curl -fsSL https://deb.nodesource.com/setup_18.x | sudo -E bash -
sudo apt install nodejs
```

### CentOS/RHEL
```bash
curl -fsSL https://rpm.nodesource.com/setup_18.x | sudo bash -
sudo dnf install nodejs
```

### Installation n8n
```bash
sudo npm install -g n8n
```

## Étape 6 : Configuration n8n comme service systemd

Créer le fichier service :
```bash
sudo nano /etc/systemd/system/n8n.service
```

Contenu :
```ini
[Unit]
Description=n8n - Workflow Automation
After=network.target

[Service]
Type=simple
User=n8n
ExecStart=/usr/bin/n8n
Restart=on-failure
Environment="N8N_PORT=5678"
Environment="N8N_PROTOCOL=http"
Environment="N8N_HOST=localhost"

[Install]
WantedBy=multi-user.target
```

Activer et démarrer :
```bash
sudo useradd -r -s /bin/false n8n
sudo systemctl daemon-reload
sudo systemctl enable n8n
sudo systemctl start n8n
```

Vérifier :
```bash
sudo systemctl status n8n
```

## Étape 7 : Configuration Firewall (si nécessaire)

### UFW (Ubuntu)
```bash
sudo ufw allow 5678/tcp
sudo ufw allow 8932/tcp
```

### Firewalld (CentOS)
```bash
sudo firewall-cmd --permanent --add-port=5678/tcp
sudo firewall-cmd --permanent --add-port=8932/tcp
sudo firewall-cmd --reload
```

## Étape 8 : Import des Workflows

1. Ouvrir http://localhost:5678
2. Créer un compte
3. Importer les workflows depuis `n8n_workflows/`

## Étape 9 : Configuration Gmail API

Suivre les mêmes étapes que pour Windows (voir INSTALL_WINDOWS.md)

## Étape 10 : Test du Système

```bash
# Test connexion base
PGPASSWORD=admin psql -h localhost -p 8932 -U postgres -d suivi_commande -c "SELECT version();"

# Test Python
cd python_scripts
source venv/bin/activate
python run_bl_extraction.py --help

# Test n8n
curl http://localhost:5678/healthz
```

## Automatisation du Démarrage

### Script de démarrage complet
Créer `/usr/local/bin/start-suivi-commandes.sh` :
```bash
#!/bin/bash
sudo systemctl start postgresql
sudo systemctl start n8n
echo "Système démarré"
```

Rendre exécutable :
```bash
sudo chmod +x /usr/local/bin/start-suivi-commandes.sh
```

## Résolution de Problèmes

### PostgreSQL ne démarre pas
```bash
sudo systemctl status postgresql
sudo journalctl -u postgresql -n 50
```

### n8n ne démarre pas
```bash
sudo systemctl status n8n
sudo journalctl -u n8n -n 50
```

### Port déjà utilisé
```bash
# Vérifier qui utilise le port
sudo lsof -i :5678
sudo lsof -i :8932

# Tuer le processus si nécessaire
sudo kill <PID>
```

### Problèmes de permissions
```bash
# PostgreSQL
sudo chown -R postgres:postgres /var/lib/postgresql/14

# Fichiers projet
sudo chown -R $USER:$USER /home/user/suivi_commandes
```

## Prochaines Étapes

1. Consulter le [Manuel Utilisateur](../user_guide/USER_MANUAL.md)
2. Configurer les backups automatiques
3. Configurer la supervision avec le script `monitor.py`

## Support

Pour toute question :
- Consultez la [FAQ](../user_guide/FAQ.md)
- Consultez le [Guide de Dépannage](../user_guide/TROUBLESHOOTING.md)
