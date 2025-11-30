# 🚀 Guide de Déploiement en Production

## Système de Suivi des Commandes Fournisseurs

Ce guide détaille les étapes pour déployer le système en production.

---

## 📋 Table des Matières

1. [Prérequis](#prérequis)
2. [Architecture de Production](#architecture-de-production)
3. [Méthode 1 : Déploiement avec Docker (Recommandé)](#méthode-1--déploiement-avec-docker-recommandé)
4. [Méthode 2 : Installation Manuelle](#méthode-2--installation-manuelle)
5. [Configuration de Sécurité](#configuration-de-sécurité)
6. [Sauvegarde et Restauration](#sauvegarde-et-restauration)
7. [Monitoring et Maintenance](#monitoring-et-maintenance)
8. [Dépannage](#dépannage)

---

## 🔧 Prérequis

### Matériel Recommandé

- **CPU** : 2 cores minimum (4 cores recommandé)
- **RAM** : 4 GB minimum (8 GB recommandé)
- **Stockage** : 50 GB minimum (SSD recommandé)
- **OS** : Ubuntu 20.04 LTS ou supérieur, Debian 11+, CentOS 8+

### Logiciels Requis

#### Pour Docker (Méthode 1)
- Docker Engine 20.10+
- Docker Compose 2.0+

#### Pour Installation Manuelle (Méthode 2)
- PostgreSQL 14+
- Client psql

### Réseau

- Port **5432** pour PostgreSQL (à sécuriser avec firewall)
- Accès SSH pour administration

---

## 🏗️ Architecture de Production

```
┌─────────────────────────────────────────┐
│     Application Server (Future)         │
│  ┌───────────────────────────────────┐  │
│  │   Backend API (Python/Node.js)    │  │
│  └───────────────┬───────────────────┘  │
│                  │                       │
│                  ↓                       │
│  ┌───────────────────────────────────┐  │
│  │   PostgreSQL Database Server      │  │
│  │   - Port: 5432                    │  │
│  │   - Database: suivi_commande      │  │
│  │   - User: app_user                │  │
│  └───────────────────────────────────┘  │
│                  │                       │
│                  ↓                       │
│  ┌───────────────────────────────────┐  │
│  │   Backup Storage                  │  │
│  │   - Daily automated backups       │  │
│  │   - Retention: 30 days            │  │
│  └───────────────────────────────────┘  │
└─────────────────────────────────────────┘
```

---

## 🐳 Méthode 1 : Déploiement avec Docker (Recommandé)

### Avantages
- ✅ Isolation complète
- ✅ Déploiement rapide et reproductible
- ✅ Gestion simplifiée des versions
- ✅ Facilite les sauvegardes

### Étape 1 : Installation de Docker

```bash
# Ubuntu/Debian
curl -fsSL https://get.docker.com -o get-docker.sh
sudo sh get-docker.sh
sudo usermod -aG docker $USER

# Installer Docker Compose
sudo apt-get update
sudo apt-get install docker-compose-plugin
```

### Étape 2 : Configuration de l'Environnement

```bash
# Cloner le repository
git clone <votre-repo>
cd suivi_commandes

# Copier et configurer les variables d'environnement
cp .env.example .env
nano .env  # Modifier les valeurs (voir section Configuration)
```

### Étape 3 : Lancer la Base de Données

```bash
# Démarrer PostgreSQL avec Docker Compose
docker-compose up -d

# Vérifier que le conteneur fonctionne
docker-compose ps

# Voir les logs
docker-compose logs -f postgres
```

### Étape 4 : Initialiser la Base de Données

```bash
# Exécuter le script d'installation
./scripts/deploy_production.sh

# OU manuellement :
docker-compose exec postgres psql -U postgres -d suivi_commande -f /docker-entrypoint-initdb.d/01_create_schema.sql
# ... répéter pour tous les fichiers SQL dans l'ordre
```

### Étape 5 : Vérification

```bash
# Tester la connexion
docker-compose exec postgres psql -U postgres -d suivi_commande -c "SELECT version();"

# Vérifier les tables
docker-compose exec postgres psql -U postgres -d suivi_commande -c "\dt"

# Vérifier les données
docker-compose exec postgres psql -U postgres -d suivi_commande -c "SELECT COUNT(*) FROM supplier;"
```

---

## 🔧 Méthode 2 : Installation Manuelle

### Étape 1 : Installation de PostgreSQL

#### Ubuntu/Debian
```bash
# Ajouter le repository PostgreSQL
sudo sh -c 'echo "deb http://apt.postgresql.org/pub/repos/apt $(lsb_release -cs)-pgdg main" > /etc/apt/sources.list.d/pgdg.list'
wget --quiet -O - https://www.postgresql.org/media/keys/ACCC4CF8.asc | sudo apt-key add -

# Installer PostgreSQL 14
sudo apt-get update
sudo apt-get install postgresql-14 postgresql-contrib-14
```

#### CentOS/RHEL
```bash
# Installer le repository
sudo yum install -y https://download.postgresql.org/pub/repos/yum/reporpms/EL-8-x86_64/pgdg-redhat-repo-latest.noarch.rpm

# Installer PostgreSQL 14
sudo yum install -y postgresql14-server postgresql14-contrib

# Initialiser
sudo /usr/pgsql-14/bin/postgresql-14-setup initdb
sudo systemctl enable postgresql-14
sudo systemctl start postgresql-14
```

### Étape 2 : Configuration PostgreSQL

```bash
# Éditer postgresql.conf
sudo nano /etc/postgresql/14/main/postgresql.conf

# Modifier ces paramètres :
# listen_addresses = 'localhost'  # Pour production locale
# port = 5432
# max_connections = 100
# shared_buffers = 256MB
# effective_cache_size = 1GB
# work_mem = 4MB
# maintenance_work_mem = 64MB

# Éditer pg_hba.conf pour la sécurité
sudo nano /etc/postgresql/14/main/pg_hba.conf

# Ajouter :
# local   suivi_commande    app_user                          md5
# host    suivi_commande    app_user    127.0.0.1/32          md5

# Redémarrer PostgreSQL
sudo systemctl restart postgresql
```

### Étape 3 : Créer la Base de Données

```bash
# Se connecter en tant que postgres
sudo -u postgres psql

# Dans psql :
CREATE DATABASE suivi_commande
    WITH OWNER = postgres
    ENCODING = 'UTF8'
    LC_COLLATE = 'fr_FR.UTF-8'
    LC_CTYPE = 'fr_FR.UTF-8'
    TEMPLATE = template0;

-- Créer un utilisateur pour l'application
CREATE USER app_user WITH PASSWORD 'votre_mot_de_passe_fort';
GRANT ALL PRIVILEGES ON DATABASE suivi_commande TO app_user;

\q
```

### Étape 4 : Initialiser le Schéma

```bash
# Se placer dans le répertoire du projet
cd /opt/suivi_commandes

# Exécuter les scripts SQL dans l'ordre
psql -U postgres -d suivi_commande -f database/01_create_schema.sql
psql -U postgres -d suivi_commande -f database/02_create_tables_reference.sql
psql -U postgres -d suivi_commande -f database/03_create_tables_transactions.sql
psql -U postgres -d suivi_commande -f database/04_create_tables_communication.sql
psql -U postgres -d suivi_commande -f database/05_create_indexes.sql
psql -U postgres -d suivi_commande -f database/06_create_views.sql

# Pour production : NE PAS exécuter les données de test
# psql -U postgres -d suivi_commande -f database/07_seed_suppliers.sql
# psql -U postgres -d suivi_commande -f database/08_seed_test_data.sql
```

---

## 🔒 Configuration de Sécurité

### 1. Mots de Passe Forts

```bash
# Générer un mot de passe fort
openssl rand -base64 32
```

### 2. Firewall

```bash
# Ubuntu/Debian avec ufw
sudo ufw allow ssh
sudo ufw allow from 192.168.1.0/24 to any port 5432  # Limiter à votre réseau
sudo ufw enable

# CentOS/RHEL avec firewalld
sudo firewall-cmd --permanent --add-service=postgresql
sudo firewall-cmd --permanent --add-rich-rule='rule family="ipv4" source address="192.168.1.0/24" port port="5432" protocol="tcp" accept'
sudo firewall-cmd --reload
```

### 3. SSL/TLS pour PostgreSQL

```bash
# Générer un certificat auto-signé
sudo openssl req -new -x509 -days 365 -nodes -text \
  -out /etc/postgresql/14/main/server.crt \
  -keyout /etc/postgresql/14/main/server.key

sudo chmod og-rwx /etc/postgresql/14/main/server.key

# Dans postgresql.conf
# ssl = on
# ssl_cert_file = '/etc/postgresql/14/main/server.crt'
# ssl_key_file = '/etc/postgresql/14/main/server.key'
```

### 4. Permissions des Fichiers

```bash
# Protéger le fichier .env
chmod 600 .env

# Propriétaire des fichiers
sudo chown -R app_user:app_user /opt/suivi_commandes
```

### 5. Audit et Logs

```bash
# Dans postgresql.conf
# log_connections = on
# log_disconnections = on
# log_duration = on
# log_statement = 'mod'  # Log INSERT, UPDATE, DELETE

# Vérifier les logs
sudo tail -f /var/log/postgresql/postgresql-14-main.log
```

---

## 💾 Sauvegarde et Restauration

### Sauvegardes Automatiques

```bash
# Créer un script de backup
sudo nano /opt/suivi_commandes/scripts/backup.sh

# Voir scripts/backup.sh pour le contenu

# Rendre exécutable
sudo chmod +x /opt/suivi_commandes/scripts/backup.sh

# Ajouter à crontab (backup quotidien à 2h du matin)
sudo crontab -e
0 2 * * * /opt/suivi_commandes/scripts/backup.sh
```

### Backup Manuel

```bash
# Backup complet
pg_dump -U postgres -d suivi_commande -F c -f backup_$(date +%Y%m%d_%H%M%S).dump

# Backup SQL (plus lisible)
pg_dump -U postgres -d suivi_commande -f backup_$(date +%Y%m%d_%H%M%S).sql
```

### Restauration

```bash
# Restaurer depuis un dump custom
pg_restore -U postgres -d suivi_commande -c backup_20250130_020000.dump

# Restaurer depuis un fichier SQL
psql -U postgres -d suivi_commande -f backup_20250130_020000.sql
```

### Sauvegarde avec Docker

```bash
# Backup
docker-compose exec postgres pg_dump -U postgres -d suivi_commande -F c > backup_$(date +%Y%m%d_%H%M%S).dump

# Restauration
cat backup_20250130_020000.dump | docker-compose exec -T postgres pg_restore -U postgres -d suivi_commande -c
```

---

## 📊 Monitoring et Maintenance

### 1. Surveillance de l'Espace Disque

```bash
# Taille de la base de données
psql -U postgres -d suivi_commande -c "SELECT pg_size_pretty(pg_database_size('suivi_commande'));"

# Taille par table
psql -U postgres -d suivi_commande -c "
SELECT
    schemaname,
    tablename,
    pg_size_pretty(pg_total_relation_size(schemaname||'.'||tablename)) AS size
FROM pg_tables
WHERE schemaname = 'public'
ORDER BY pg_total_relation_size(schemaname||'.'||tablename) DESC;"
```

### 2. Surveillance des Performances

```bash
# Connexions actives
psql -U postgres -c "SELECT count(*) FROM pg_stat_activity WHERE datname = 'suivi_commande';"

# Requêtes lentes (> 5 secondes)
psql -U postgres -d suivi_commande -c "
SELECT pid, now() - pg_stat_activity.query_start AS duration, query
FROM pg_stat_activity
WHERE (now() - pg_stat_activity.query_start) > interval '5 seconds'
AND state = 'active';"
```

### 3. Maintenance Régulière

```bash
# VACUUM pour libérer l'espace
psql -U postgres -d suivi_commande -c "VACUUM ANALYZE;"

# Réindexer
psql -U postgres -d suivi_commande -c "REINDEX DATABASE suivi_commande;"

# Mettre à jour les statistiques
psql -U postgres -d suivi_commande -c "
ANALYZE address;
ANALYZE supplier;
ANALYZE customer;
ANALYZE product;
ANALYZE purchase_order;
ANALYZE delivery_note;
ANALYZE supplier_invoice;"
```

### 4. Monitoring avec Docker

```bash
# Stats des conteneurs
docker stats

# Logs en temps réel
docker-compose logs -f postgres

# Santé du conteneur
docker-compose ps
```

---

## 🛠️ Dépannage

### Problème : Connexion Refusée

```bash
# Vérifier que PostgreSQL est démarré
sudo systemctl status postgresql

# Vérifier le port
sudo netstat -tuln | grep 5432

# Vérifier pg_hba.conf
sudo cat /etc/postgresql/14/main/pg_hba.conf
```

### Problème : Manque d'Espace Disque

```bash
# Vérifier l'espace
df -h

# Nettoyer les anciens backups
find /opt/backups -name "*.dump" -mtime +30 -delete

# VACUUM FULL (attention : bloque les tables)
psql -U postgres -d suivi_commande -c "VACUUM FULL;"
```

### Problème : Base Corrompue

```bash
# Vérifier l'intégrité
psql -U postgres -d suivi_commande -c "
SELECT pg_class.relname, pg_class.relkind
FROM pg_class
JOIN pg_namespace ON pg_namespace.oid = pg_class.relnamespace
WHERE pg_namespace.nspname = 'public';"

# Restaurer depuis un backup
# Voir section Sauvegarde et Restauration
```

### Problème : Performances Lentes

```bash
# Identifier les index manquants
psql -U postgres -d suivi_commande -c "
SELECT schemaname, tablename, attname, n_distinct, correlation
FROM pg_stats
WHERE schemaname = 'public'
AND n_distinct > 100
ORDER BY abs(correlation) DESC;"

# Analyser une requête lente
psql -U postgres -d suivi_commande -c "EXPLAIN ANALYZE SELECT * FROM v_order_summary;"
```

---

## 📈 Mise à l'Échelle

### Réplication (Master-Slave)

Pour une haute disponibilité, configurez la réplication PostgreSQL :

```bash
# Sur le serveur MASTER
# Dans postgresql.conf :
# wal_level = replica
# max_wal_senders = 3
# wal_keep_size = 64

# Créer un utilisateur de réplication
psql -U postgres -c "CREATE ROLE replicator WITH REPLICATION LOGIN PASSWORD 'mot_de_passe_fort';"

# Sur le serveur SLAVE
# Créer une sauvegarde de base
pg_basebackup -h master_ip -D /var/lib/postgresql/14/main -U replicator -P --wal-method=stream
```

### Optimisation pour Grosse Charge

```conf
# Dans postgresql.conf pour un serveur dédié (8 GB RAM)
shared_buffers = 2GB
effective_cache_size = 6GB
maintenance_work_mem = 512MB
checkpoint_completion_target = 0.9
wal_buffers = 16MB
default_statistics_target = 100
random_page_cost = 1.1  # Pour SSD
work_mem = 10MB
min_wal_size = 1GB
max_wal_size = 4GB
```

---

## ✅ Checklist de Déploiement

- [ ] Serveur avec ressources suffisantes provisionné
- [ ] Docker installé et fonctionnel (si méthode Docker)
- [ ] PostgreSQL installé et démarré (si installation manuelle)
- [ ] Fichier `.env` configuré avec des mots de passe forts
- [ ] Base de données créée et initialisée
- [ ] Scripts SQL exécutés dans le bon ordre
- [ ] Tests de connexion réussis
- [ ] Firewall configuré
- [ ] SSL/TLS activé
- [ ] Backups automatiques configurés
- [ ] Monitoring mis en place
- [ ] Documentation accessible à l'équipe
- [ ] Plan de restauration testé

---

## 📞 Support

Pour toute question :
- Consultez la documentation dans `database/README.md`
- Vérifiez les logs PostgreSQL
- Contactez l'administrateur système

---

**Version** : 1.0
**Date** : Janvier 2025
**Auteur** : Développé avec Claude Code
