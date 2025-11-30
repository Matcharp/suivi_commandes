# Guide de Maintenance

Ce guide décrit les tâches de maintenance régulières pour assurer le bon fonctionnement du système.

---

## Maintenance Quotidienne

### 1. Vérification de l'État du Système

#### Script de Monitoring

Exécuter le script de monitoring :
```bash
python documentation/maintenance/monitor.py
```

Ce script vérifie :
- Emails traités dans les dernières 24h
- Extractions échouées
- Factures en retard

**Automatiser** (recommandé) :

**Windows (Planificateur de tâches)** :
1. Ouvrir "Planificateur de tâches"
2. Créer une tâche de base
3. Déclencheur : Quotidien, 9h00
4. Action : `python C:\chemin\vers\monitor.py`

**Linux (cron)** :
```bash
crontab -e
# Ajouter :
0 9 * * * cd /home/user/suivi_commandes && python documentation/maintenance/monitor.py >> logs/monitor.log
```

### 2. Vérification des Workflows n8n

Se connecter à http://localhost:5678 et vérifier :

1. **Executions** :
   - Pas d'erreurs dans les dernières 24h
   - Workflows actifs (switch ON)

2. **Credentials** :
   - Gmail OAuth2 : Token valide
   - PostgreSQL : Connexion active

### 3. Vérification PostgreSQL

```sql
-- Connexions actives
SELECT count(*) FROM pg_stat_activity;

-- Taille de la base
SELECT pg_size_pretty(pg_database_size('suivi_commande'));

-- Tables les plus volumineuses
SELECT
  schemaname,
  tablename,
  pg_size_pretty(pg_total_relation_size(schemaname||'.'||tablename)) AS size
FROM pg_tables
WHERE schemaname = 'public'
ORDER BY pg_total_relation_size(schemaname||'.'||tablename) DESC
LIMIT 10;
```

---

## Maintenance Hebdomadaire

### 1. Sauvegarde de la Base de Données

**Automatique** :
```bash
# Windows
documentation\maintenance\backup_database.bat

# Linux
documentation/maintenance/backup_database.sh
```

**Manuel** :
```bash
pg_dump -h localhost -p 8932 -U postgres -d suivi_commande \
  -F c -f backups/backup_$(date +%Y%m%d_%H%M%S).dump
```

**Vérifier la sauvegarde** :
```bash
# Lister le contenu
pg_restore -l backups/backup_20240115_090000.dump

# Test de restauration (base de test)
createdb suivi_commande_test
pg_restore -h localhost -p 8932 -U postgres \
  -d suivi_commande_test backups/backup_20240115_090000.dump
```

### 2. Nettoyage des Exécutions n8n

Dans n8n :
1. Settings → Executions
2. Delete old executions : Garder 1000 dernières
3. Sauvegarder

Ou via CLI :
```bash
n8n execute --prune --days=7
```

### 3. Analyse des Logs

#### PostgreSQL

```bash
# Windows
tail -n 100 "C:\Program Files\PostgreSQL\14\data\log\postgresql-*.log"

# Linux
sudo tail -n 100 /var/log/postgresql/postgresql-14-main.log
```

Chercher :
- Erreurs : `ERROR`, `FATAL`
- Requêtes lentes : `duration: >1000 ms`
- Connexions refusées

#### n8n

```bash
# Localisation
ls ~/.n8n/logs/

# Dernières erreurs
grep ERROR ~/.n8n/logs/n8n.log
```

### 4. Optimisation PostgreSQL

```sql
-- Analyser et optimiser
VACUUM ANALYZE;

-- Réindexer si nécessaire
REINDEX DATABASE suivi_commande;

-- Statistiques
SELECT
  schemaname,
  tablename,
  n_tup_ins as inserts,
  n_tup_upd as updates,
  n_tup_del as deletes,
  n_live_tup as live_rows,
  n_dead_tup as dead_rows
FROM pg_stat_user_tables
ORDER BY n_dead_tup DESC;
```

---

## Maintenance Mensuelle

### 1. Archivage des Anciennes Données

#### Vérifier l'espace disque

**Windows** :
```cmd
dir C:\ /-C
```

**Linux** :
```bash
df -h
du -sh /var/lib/postgresql/14
```

#### Archiver les emails anciens (> 6 mois)

```sql
-- Compter
SELECT COUNT(*)
FROM email_message
WHERE received_at < NOW() - INTERVAL '6 months';

-- Exporter
\copy (SELECT * FROM email_message WHERE received_at < NOW() - INTERVAL '6 months') TO 'archive_emails_6m.csv' CSV HEADER

-- Supprimer (ATTENTION : faire un backup avant !)
DELETE FROM email_attachment
WHERE email_id IN (
  SELECT email_id FROM email_message
  WHERE received_at < NOW() - INTERVAL '6 months'
);

DELETE FROM email_message
WHERE received_at < NOW() - INTERVAL '6 months';

-- Libérer l'espace
VACUUM FULL;
```

### 2. Mise à Jour des Composants

#### PostgreSQL

Vérifier les mises à jour de sécurité :
```bash
# Windows : Vérifier sur postgresql.org
# Linux
sudo apt update
sudo apt list --upgradable | grep postgresql
```

**ATTENTION** : Tester sur un environnement de développement d'abord.

#### Python Packages

```bash
cd python_scripts

# Lister les packages obsolètes
pip list --outdated

# Mettre à jour un package
pip install --upgrade <package>

# Ou tous (risqué)
pip install --upgrade -r requirements.txt
```

**Tester après mise à jour** :
```bash
python python_wrapper/run_bl_extraction.py --help
```

#### n8n

```bash
# Vérifier la version actuelle
n8n --version

# Mettre à jour
npm update -g n8n

# Vérifier
n8n --version
```

**Redémarrer n8n** après mise à jour.

### 3. Revue des Performances

#### Requêtes SQL les plus lentes

```sql
SELECT
  query,
  calls,
  total_exec_time,
  mean_exec_time,
  max_exec_time
FROM pg_stat_statements
ORDER BY mean_exec_time DESC
LIMIT 10;
```

*Nécessite l'extension `pg_stat_statements`*

#### Créer des Index Supplémentaires

Analyser les requêtes lentes et créer des index :

```sql
-- Exemple : index sur supplier_id
CREATE INDEX idx_po_supplier ON purchase_order(supplier_id);

-- Index composite
CREATE INDEX idx_email_sender_date ON email_message(sender_email, received_at DESC);
```

### 4. Nettoyage des Fichiers

```bash
# Supprimer les anciens logs (> 30 jours)
# Windows
forfiles /p "C:\chemin\logs" /s /m *.log /d -30 /c "cmd /c del @path"

# Linux
find logs/ -name "*.log" -mtime +30 -delete

# Supprimer les anciens backups (> 90 jours)
find backups/ -name "*.dump" -mtime +90 -delete
```

### 5. Audit de Sécurité

```sql
-- Utilisateurs PostgreSQL
SELECT usename, usesuper, usecreatedb
FROM pg_user;

-- Permissions
SELECT grantee, privilege_type
FROM information_schema.role_table_grants
WHERE table_name = 'supplier_invoice';

-- Connexions récentes
SELECT
  usename,
  application_name,
  client_addr,
  backend_start
FROM pg_stat_activity;
```

**Bonnes pratiques** :
- Changer le mot de passe `admin` par défaut
- Créer des utilisateurs spécifiques (lecture seule, etc.)
- Limiter les connexions réseau

---

## Maintenance Trimestrielle

### 1. Test de Restauration Complet

1. Sauvegarder la base actuelle
2. Créer une base de test
3. Restaurer depuis un backup
4. Vérifier l'intégrité des données
5. Tester les workflows n8n sur la base de test

```bash
# Backup
pg_dump -h localhost -p 8932 -U postgres -d suivi_commande \
  -F c -f backups/backup_test_restoration.dump

# Créer base de test
createdb -h localhost -p 8932 -U postgres suivi_commande_test

# Restaurer
pg_restore -h localhost -p 8932 -U postgres \
  -d suivi_commande_test backups/backup_test_restoration.dump

# Vérifier
psql -h localhost -p 8932 -U postgres -d suivi_commande_test \
  -c "SELECT COUNT(*) FROM email_message;"

# Nettoyer
dropdb -h localhost -p 8932 -U postgres suivi_commande_test
```

### 2. Revue de la Configuration

- Vérifier que les paramètres PostgreSQL sont optimaux
- Vérifier que les workflows n8n sont efficaces
- Vérifier que les templates Python sont à jour

### 3. Documentation

- Mettre à jour la documentation si nécessaire
- Documenter les problèmes rencontrés et solutions
- Créer un changelog

---

## Checklist de Maintenance

### Quotidien
- [ ] Exécuter `monitor.py`
- [ ] Vérifier les exécutions n8n (pas d'erreurs)
- [ ] Vérifier l'espace disque

### Hebdomadaire
- [ ] Backup de la base de données
- [ ] Nettoyer les anciennes exécutions n8n
- [ ] Analyser les logs
- [ ] VACUUM ANALYZE PostgreSQL

### Mensuel
- [ ] Archiver les anciennes données
- [ ] Mettre à jour les packages Python
- [ ] Mettre à jour n8n
- [ ] Revue des performances
- [ ] Nettoyage des fichiers logs
- [ ] Audit de sécurité

### Trimestriel
- [ ] Test de restauration complet
- [ ] Revue de la configuration
- [ ] Mise à jour de la documentation
- [ ] Planification des évolutions

---

## Scripts Utiles

### Nettoyage Automatique

Créer un script `cleanup.sql` :

```sql
-- Supprimer les emails de plus de 1 an
DELETE FROM email_attachment
WHERE email_id IN (
  SELECT email_id FROM email_message
  WHERE received_at < NOW() - INTERVAL '1 year'
);

DELETE FROM email_message
WHERE received_at < NOW() - INTERVAL '1 year';

-- Vacuum
VACUUM ANALYZE;

-- Statistiques
SELECT
  'Emails restants' as metric,
  COUNT(*) as value
FROM email_message

UNION ALL

SELECT
  'Taille base',
  pg_size_pretty(pg_database_size('suivi_commande'))

UNION ALL

SELECT
  'Espace libéré',
  pg_size_pretty(pg_total_relation_size('email_message'));
```

Exécuter :
```bash
psql -h localhost -p 8932 -U postgres -d suivi_commande -f cleanup.sql
```

### Monitoring Avancé

Créer `monitoring_advanced.sql` :

```sql
-- Dashboard complet
SELECT 'Emails aujourd''hui' as metric, COUNT(*)::text as value
FROM email_message
WHERE DATE(received_at) = CURRENT_DATE

UNION ALL

SELECT 'PDFs traités', COUNT(*)::text
FROM email_attachment
WHERE DATE(created_at) = CURRENT_DATE AND processing_status = 'COMPLETED'

UNION ALL

SELECT 'Erreurs aujourd''hui', COUNT(*)::text
FROM email_attachment
WHERE DATE(created_at) = CURRENT_DATE AND processing_status = 'ERROR'

UNION ALL

SELECT 'Factures en retard', COUNT(*)::text
FROM v_invoice_payment_status
WHERE payment_category = 'OVERDUE'

UNION ALL

SELECT 'Taille base', pg_size_pretty(pg_database_size('suivi_commande'))

UNION ALL

SELECT 'Connexions actives', COUNT(*)::text
FROM pg_stat_activity;
```

---

## Alertes et Notifications

### Configuration Alertes Email

Dans n8n, créer un workflow `99_monitoring_alerts` :

1. **Trigger** : Cron (quotidien, 9h)
2. **PostgreSQL** : Requête vérification
3. **IF** : Si erreurs > 0
4. **Email** : Envoyer alerte

**Requête de vérification** :
```sql
SELECT
  (SELECT COUNT(*) FROM email_attachment
   WHERE processing_status = 'ERROR'
   AND created_at >= NOW() - INTERVAL '24 hours') as errors,

  (SELECT COUNT(*) FROM v_invoice_payment_status
   WHERE payment_category = 'OVERDUE') as overdue;
```

---

## En Cas de Problème

### Base Corrompue

1. Arrêter PostgreSQL
2. Vérifier l'intégrité :
   ```bash
   pg_dump -h localhost -p 8932 -U postgres -d suivi_commande \
     --no-owner --no-privileges -f test_integrity.sql
   ```
3. Si erreurs, restaurer depuis backup
4. Si pas d'erreurs, redémarrer PostgreSQL

### Perte de Données

1. **NE PAS PANIQUER**
2. Arrêter toutes les opérations
3. Restaurer depuis le dernier backup
4. Analyser la cause
5. Documenter l'incident

### Performances Dégradées

1. Analyser les requêtes lentes
2. Vérifier l'espace disque
3. Exécuter VACUUM ANALYZE
4. Vérifier les index
5. Archiver les anciennes données

---

## Support

Pour toute question :
- Consultez [TROUBLESHOOTING.md](../user_guide/TROUBLESHOOTING.md)
- Consultez [FAQ.md](../user_guide/FAQ.md)
- Consultez [BACKUP_RESTORE.md](BACKUP_RESTORE.md)
