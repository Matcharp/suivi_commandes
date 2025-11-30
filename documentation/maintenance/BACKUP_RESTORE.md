# Guide de Sauvegarde et Restauration

Ce guide décrit comment sauvegarder et restaurer la base de données PostgreSQL.

---

## Stratégie de Sauvegarde

### Recommandations

- **Quotidien** : Backup complet automatique
- **Hebdomadaire** : Backup + test de restauration
- **Mensuel** : Backup archivé hors site
- **Avant maintenance** : Backup systématique

### Rétention

- Backups quotidiens : 7 jours
- Backups hebdomadaires : 4 semaines
- Backups mensuels : 12 mois

---

## Sauvegarde Complète

### Méthode 1 : Script Automatique (Recommandé)

#### Windows

```cmd
documentation\maintenance\backup_database.bat
```

Le script :
- Crée un backup au format `.dump`
- Nomme le fichier avec la date et l'heure
- Stocke dans `backups/`
- Supprime les backups de plus de 30 jours

#### Linux

```bash
documentation/maintenance/backup_database.sh
```

**Automatiser avec cron** :
```bash
crontab -e

# Backup quotidien à 2h du matin
0 2 * * * /home/user/suivi_commandes/documentation/maintenance/backup_database.sh >> /home/user/suivi_commandes/logs/backup.log 2>&1
```

### Méthode 2 : Manuel

#### Format Custom (recommandé)

```bash
pg_dump -h localhost -p 8932 -U postgres -d suivi_commande \
  -F c \
  -f backups/backup_$(date +%Y%m%d_%H%M%S).dump
```

**Avantages** :
- Compression automatique
- Restauration sélective possible
- Restauration parallèle

#### Format SQL Plain

```bash
pg_dump -h localhost -p 8932 -U postgres -d suivi_commande \
  -F p \
  -f backups/backup_$(date +%Y%m%d_%H%M%S).sql
```

**Avantages** :
- Fichier texte lisible
- Éditable si nécessaire
- Compatible avec toutes versions PostgreSQL

#### Format Directory

```bash
pg_dump -h localhost -p 8932 -U postgres -d suivi_commande \
  -F d \
  -j 4 \
  -f backups/backup_$(date +%Y%m%d_%H%M%S)
```

**Avantages** :
- Dump parallèle (plus rapide)
- Restauration parallèle
- Idéal pour grandes bases

---

## Sauvegardes Sélectives

### Sauvegarder Uniquement Certaines Tables

```bash
pg_dump -h localhost -p 8932 -U postgres -d suivi_commande \
  -t email_message \
  -t email_attachment \
  -F c \
  -f backups/backup_emails_only.dump
```

### Sauvegarder Uniquement le Schéma (sans données)

```bash
pg_dump -h localhost -p 8932 -U postgres -d suivi_commande \
  --schema-only \
  -F p \
  -f backups/schema_only.sql
```

### Sauvegarder Uniquement les Données (sans schéma)

```bash
pg_dump -h localhost -p 8932 -U postgres -d suivi_commande \
  --data-only \
  -F c \
  -f backups/data_only.dump
```

### Sauvegarder avec Filtre

```bash
# Seulement les emails des 30 derniers jours
pg_dump -h localhost -p 8932 -U postgres -d suivi_commande \
  -t email_message \
  --where="received_at >= NOW() - INTERVAL '30 days'" \
  -F c \
  -f backups/recent_emails.dump
```

---

## Restauration Complète

### Méthode 1 : Restauration depuis Format Custom

```bash
# Option 1 : Créer une nouvelle base
createdb -h localhost -p 8932 -U postgres suivi_commande_restored

# Restaurer
pg_restore -h localhost -p 8932 -U postgres \
  -d suivi_commande_restored \
  backups/backup_20240115_020000.dump

# Option 2 : Restaurer dans la base existante (écrase les données)
pg_restore -h localhost -p 8932 -U postgres \
  -d suivi_commande \
  -c \  # Clean (drop) avant restauration
  backups/backup_20240115_020000.dump

# Option 3 : Restauration parallèle (plus rapide)
pg_restore -h localhost -p 8932 -U postgres \
  -d suivi_commande \
  -c \
  -j 4 \  # 4 jobs en parallèle
  backups/backup_20240115_020000.dump
```

### Méthode 2 : Restauration depuis Format SQL

```bash
psql -h localhost -p 8932 -U postgres -d suivi_commande \
  -f backups/backup_20240115_020000.sql
```

### Méthode 3 : Restauration depuis Format Directory

```bash
pg_restore -h localhost -p 8932 -U postgres \
  -d suivi_commande \
  -c \
  -j 4 \
  backups/backup_20240115_020000/
```

---

## Restauration Sélective

### Restaurer Uniquement Certaines Tables

```bash
# Lister les tables disponibles
pg_restore -l backups/backup_20240115_020000.dump

# Restaurer uniquement email_message
pg_restore -h localhost -p 8932 -U postgres \
  -d suivi_commande \
  -t email_message \
  backups/backup_20240115_020000.dump
```

### Restaurer Uniquement le Schéma

```bash
pg_restore -h localhost -p 8932 -U postgres \
  -d suivi_commande \
  --schema-only \
  backups/backup_20240115_020000.dump
```

### Restaurer Uniquement les Données

```bash
pg_restore -h localhost -p 8932 -U postgres \
  -d suivi_commande \
  --data-only \
  backups/backup_20240115_020000.dump
```

---

## Vérification de Sauvegarde

### Vérifier l'Intégrité du Fichier

```bash
# Lister le contenu
pg_restore -l backups/backup_20240115_020000.dump

# Afficher les statistiques
pg_restore --list backups/backup_20240115_020000.dump | wc -l
```

### Test de Restauration

**Procédure recommandée hebdomadaire** :

```bash
#!/bin/bash

# Variables
BACKUP_FILE="backups/backup_20240115_020000.dump"
TEST_DB="suivi_commande_test"

# 1. Créer base de test
echo "Creating test database..."
createdb -h localhost -p 8932 -U postgres $TEST_DB

# 2. Restaurer
echo "Restoring backup..."
pg_restore -h localhost -p 8932 -U postgres \
  -d $TEST_DB \
  $BACKUP_FILE

# 3. Vérifier les données
echo "Verifying data..."
psql -h localhost -p 8932 -U postgres -d $TEST_DB <<EOF
SELECT 'email_message' as table_name, COUNT(*) as rows FROM email_message
UNION ALL
SELECT 'supplier', COUNT(*) FROM supplier
UNION ALL
SELECT 'purchase_order', COUNT(*) FROM purchase_order;
EOF

# 4. Nettoyer
echo "Cleaning up..."
dropdb -h localhost -p 8932 -U postgres $TEST_DB

echo "Test completed successfully!"
```

---

## Sauvegarde Incrémentale (Avancé)

### Configuration WAL Archiving

Éditer `postgresql.conf` :

```ini
wal_level = replica
archive_mode = on
archive_command = 'cp %p /path/to/archive/%f'
```

Redémarrer PostgreSQL.

### Backup de Base (Base Backup)

```bash
pg_basebackup -h localhost -p 8932 -U postgres \
  -D /path/to/basebackup \
  -F tar \
  -z \
  -P
```

### Restauration Point-in-Time

**Scénario** : Restaurer la base à 14h00 le 15/01/2024

```bash
# 1. Arrêter PostgreSQL
sudo systemctl stop postgresql

# 2. Sauvegarder le data directory actuel
mv /var/lib/postgresql/14/main /var/lib/postgresql/14/main.old

# 3. Extraire le base backup
mkdir /var/lib/postgresql/14/main
tar -xzf basebackup.tar.gz -C /var/lib/postgresql/14/main

# 4. Créer recovery.conf
cat > /var/lib/postgresql/14/main/recovery.conf <<EOF
restore_command = 'cp /path/to/archive/%f %p'
recovery_target_time = '2024-01-15 14:00:00'
EOF

# 5. Démarrer PostgreSQL
sudo systemctl start postgresql

# 6. Vérifier
psql -U postgres -c "SELECT pg_is_in_recovery();"
```

---

## Sauvegarde Hors Site

### Méthode 1 : Copie Manuelle

```bash
# Créer backup
pg_dump -h localhost -p 8932 -U postgres -d suivi_commande \
  -F c -f /tmp/backup.dump

# Copier vers serveur distant (SCP)
scp /tmp/backup.dump user@remote-server:/backups/

# Ou vers cloud (AWS S3)
aws s3 cp /tmp/backup.dump s3://my-bucket/backups/backup_$(date +%Y%m%d).dump
```

### Méthode 2 : Automatisation avec Script

**backup_to_cloud.sh** :

```bash
#!/bin/bash

# Configuration
DB_HOST="localhost"
DB_PORT="8932"
DB_NAME="suivi_commande"
DB_USER="postgres"
BACKUP_DIR="/tmp"
REMOTE_DIR="user@remote:/backups"

# Créer backup
BACKUP_FILE="$BACKUP_DIR/backup_$(date +%Y%m%d_%H%M%S).dump"
pg_dump -h $DB_HOST -p $DB_PORT -U $DB_USER -d $DB_NAME \
  -F c -f $BACKUP_FILE

# Compresser
gzip $BACKUP_FILE

# Copier vers serveur distant
scp $BACKUP_FILE.gz $REMOTE_DIR/

# Nettoyer
rm $BACKUP_FILE.gz

echo "Backup uploaded successfully!"
```

---

## Planification des Sauvegardes

### Windows (Planificateur de Tâches)

1. Ouvrir "Planificateur de tâches"
2. Créer une tâche de base
3. Nom : "Backup Suivi Commandes"
4. Déclencheur : Quotidien, 2h00
5. Action : Démarrer un programme
   - Programme : `cmd.exe`
   - Arguments : `/c C:\chemin\vers\backup_database.bat`
6. Conditions :
   - Démarrer uniquement si l'ordinateur est sur secteur
   - Réveiller l'ordinateur pour exécuter la tâche

### Linux (cron)

```bash
crontab -e

# Backup quotidien à 2h
0 2 * * * /home/user/suivi_commandes/documentation/maintenance/backup_database.sh >> /home/user/suivi_commandes/logs/backup.log 2>&1

# Backup hebdomadaire (dimanche) vers cloud
0 3 * * 0 /home/user/suivi_commandes/documentation/maintenance/backup_to_cloud.sh >> /home/user/suivi_commandes/logs/backup_cloud.log 2>&1

# Nettoyage mensuel (1er du mois)
0 4 1 * * find /home/user/suivi_commandes/backups -name "*.dump" -mtime +90 -delete
```

---

## Scénarios de Restauration

### Scénario 1 : Restauration après Erreur Utilisateur

**Situation** : Suppression accidentelle de données

```sql
-- Oh non ! Suppression accidentelle
DELETE FROM supplier WHERE supplier_id = 5;

-- Solution : Restaurer la table supplier depuis backup
```

**Procédure** :

```bash
# 1. Créer une base temporaire
createdb temp_restore

# 2. Restaurer uniquement la table supplier
pg_restore -h localhost -p 8932 -U postgres \
  -d temp_restore \
  -t supplier \
  backups/last_backup.dump

# 3. Exporter les données manquantes
pg_dump -h localhost -p 8932 -U postgres -d temp_restore \
  -t supplier \
  --data-only \
  --where="supplier_id = 5" \
  -f supplier_5.sql

# 4. Importer dans la vraie base
psql -h localhost -p 8932 -U postgres -d suivi_commande \
  -f supplier_5.sql

# 5. Nettoyer
dropdb temp_restore
rm supplier_5.sql
```

### Scénario 2 : Migration vers Nouveau Serveur

```bash
# Sur l'ancien serveur
pg_dump -h old-server -p 8932 -U postgres -d suivi_commande \
  -F c -f backup_migration.dump

# Copier vers nouveau serveur
scp backup_migration.dump new-server:/tmp/

# Sur le nouveau serveur
createdb -h localhost -p 8932 -U postgres suivi_commande
pg_restore -h localhost -p 8932 -U postgres \
  -d suivi_commande \
  /tmp/backup_migration.dump

# Vérifier
psql -h localhost -p 8932 -U postgres -d suivi_commande \
  -c "SELECT COUNT(*) FROM email_message;"
```

### Scénario 3 : Downgrade après Mise à Jour Problématique

```bash
# 1. Arrêter l'application
# 2. Restaurer depuis backup pré-mise-à-jour
pg_restore -h localhost -p 8932 -U postgres \
  -d suivi_commande \
  -c \
  backups/backup_before_upgrade.dump

# 3. Redémarrer l'application
# 4. Vérifier que tout fonctionne
```

---

## Bonnes Pratiques

### À Faire ✅

- Automatiser les backups quotidiens
- Tester les restaurations régulièrement
- Stocker les backups hors site
- Documenter la procédure de restauration
- Chiffrer les backups sensibles
- Vérifier l'intégrité des backups
- Maintenir plusieurs générations de backups

### À Ne Pas Faire ❌

- Ne jamais avoir un seul backup
- Ne jamais stocker uniquement sur le même serveur
- Ne jamais supposer qu'un backup fonctionne sans test
- Ne jamais supprimer les anciens backups sans vérifier les nouveaux
- Ne jamais restaurer directement en production sans test

---

## Checklist de Sauvegarde

### Quotidien
- [ ] Backup automatique exécuté
- [ ] Vérifier que le fichier existe
- [ ] Vérifier la taille du fichier (cohérente)

### Hebdomadaire
- [ ] Test de restauration sur base de test
- [ ] Vérification intégrité des données
- [ ] Copie vers stockage hors site

### Mensuel
- [ ] Archivage long terme
- [ ] Nettoyage anciens backups
- [ ] Test de restauration complète
- [ ] Révision de la procédure

---

## Support

Pour toute question :
- Consultez [MAINTENANCE_GUIDE.md](MAINTENANCE_GUIDE.md)
- Consultez [TROUBLESHOOTING.md](../user_guide/TROUBLESHOOTING.md)
