# 🏥 Système de Suivi des Commandes Fournisseurs

Système automatisé de suivi des commandes fournisseurs pour cabinet dentaire.

## 📋 Description

Ce projet permet de gérer et suivre automatiquement :
- Les bons de commande fournisseurs
- Les bons de livraison
- Les factures
- Les paiements
- Les emails de communication

## 🚀 Démarrage Rapide

### Option 1 : Déploiement Docker (Recommandé)

```bash
# 1. Cloner le repository
git clone <votre-repo>
cd suivi_commandes

# 2. Configurer l'environnement
cp .env.example .env
nano .env  # Modifier les mots de passe

# 3. Déployer
./scripts/deploy_production.sh
```

### Option 2 : Installation Manuelle

Voir le guide complet dans [DEPLOYMENT.md](DEPLOYMENT.md)

## 📁 Structure du Projet

```
suivi_commandes/
├── database/              # Scripts SQL
│   ├── 01_create_schema.sql
│   ├── 02_create_tables_reference.sql
│   ├── ...
│   └── README.md
├── scripts/               # Scripts de déploiement et maintenance
│   ├── deploy_production.sh
│   ├── backup.sh
│   ├── restore.sh
│   └── check_health.sh
├── config/                # Fichiers de configuration
│   ├── postgresql.conf
│   └── pgadmin-servers.json
├── docker-compose.yml     # Configuration Docker
├── Dockerfile            # Image PostgreSQL personnalisée
├── .env.example          # Variables d'environnement (modèle)
├── DEPLOYMENT.md         # Guide de déploiement complet
└── README.md             # Ce fichier

```

## 🛠️ Commandes Utiles

### Déploiement

```bash
# Déployer en production
./scripts/deploy_production.sh

# Vérifier la santé du système
./scripts/check_health.sh
```

### Gestion de la Base de Données

```bash
# Se connecter à la base
docker compose exec postgres psql -U postgres -d suivi_commande

# Voir les tables
docker compose exec postgres psql -U postgres -d suivi_commande -c '\dt'

# Voir les statistiques
docker compose exec postgres psql -U postgres -d suivi_commande -c "SELECT * FROM v_order_summary;"
```

### Sauvegardes

```bash
# Backup manuel
./scripts/backup.sh -c

# Restaurer un backup
./scripts/restore.sh backups/backup_20250130_020000.dump

# Configurer les backups automatiques (crontab)
crontab -e
# Ajouter : 0 2 * * * /opt/suivi_commandes/scripts/backup.sh -c
```

### Monitoring

```bash
# Voir les logs
docker compose logs -f postgres

# Voir les conteneurs
docker compose ps

# Statistiques des conteneurs
docker stats
```

## 📊 Base de Données

### Tables Principales

- **supplier** - Fournisseurs (5 dans les données de test)
- **purchase_order** - Bons de commande
- **delivery_note** - Bons de livraison
- **supplier_invoice** - Factures
- **email_message** - Emails reçus

### Vues de Contrôle

- **v_order_delivery_gaps** - Écarts entre commandes et livraisons
- **v_delivery_invoice_gaps** - Écarts entre livraisons et factures
- **v_invoice_payment_status** - Statut des paiements
- **v_order_summary** - Synthèse complète des commandes

Voir [database/README.md](database/README.md) pour plus de détails.

## 🔒 Sécurité

### Points Importants

1. **Changer les mots de passe** dans `.env`
2. **Configurer le firewall** (voir DEPLOYMENT.md)
3. **Activer SSL/TLS** en production
4. **Sauvegardes régulières** (configurées automatiquement)
5. **Limiter les accès réseau** aux IPs autorisées

## 📖 Documentation

- **[DEPLOYMENT.md](DEPLOYMENT.md)** - Guide de déploiement complet
- **[database/README.md](database/README.md)** - Documentation de la base de données

## 🧪 Développement

### Données de Test

```bash
# Charger les fournisseurs de référence
docker compose exec postgres psql -U postgres -d suivi_commande -f /docker-entrypoint-initdb.d/07_seed_suppliers.sql

# Charger les données de test
docker compose exec postgres psql -U postgres -d suivi_commande -f /docker-entrypoint-initdb.d/08_seed_test_data.sql
```

### Réinitialisation

```bash
# Supprimer toutes les données
docker compose exec postgres psql -U postgres -d suivi_commande -f /docker-entrypoint-initdb.d/99_rollback.sql

# Recréer la structure
./scripts/deploy_production.sh
```

## 🆘 Dépannage

### Problème de Connexion

```bash
# Vérifier que PostgreSQL est démarré
docker compose ps

# Voir les logs
docker compose logs postgres

# Redémarrer
docker compose restart postgres
```

### Problème d'Espace Disque

```bash
# Vérifier l'espace
df -h

# Nettoyer les anciens backups
find backups -name "*.dump*" -mtime +30 -delete

# VACUUM
docker compose exec postgres psql -U postgres -d suivi_commande -c "VACUUM ANALYZE;"
```

## 📞 Support

Pour toute question ou problème :
1. Consultez [DEPLOYMENT.md](DEPLOYMENT.md)
2. Vérifiez les logs : `docker compose logs postgres`
3. Utilisez le script de santé : `./scripts/check_health.sh`

## 📝 Licence

Projet propriétaire - Cabinet dentaire Dr. Martin

## 👨‍💻 Auteur

Développé avec Claude Code - Janvier 2025

---

**Version** : 1.0
**Dernière mise à jour** : 30 janvier 2025
