#!/bin/bash

# =============================================================================
# SCRIPT DE VÉRIFICATION DE SANTÉ
# Système de Suivi des Commandes Fournisseurs
# =============================================================================
#
# Ce script vérifie l'état de santé de la base de données
#
# Usage:
#   ./scripts/check_health.sh
#
# =============================================================================

set -e

# Couleurs pour l'affichage
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Charger les variables d'environnement
if [ -f .env ]; then
    set -a
    source .env
    set +a
fi

DB_NAME=${POSTGRES_DB:-suivi_commande}
DB_USER=${POSTGRES_USER:-postgres}

# Fonctions d'affichage
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[✓]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[⚠]${NC} $1"
}

log_error() {
    echo -e "${RED}[✗]${NC} $1"
}

# Banner
echo "============================================================"
echo " 🏥 VÉRIFICATION DE SANTÉ"
echo " Système de Suivi des Commandes Fournisseurs"
echo "============================================================"
echo ""

# 1. Vérifier Docker
log_info "1. Vérification de Docker..."
if docker compose ps postgres | grep -q "Up"; then
    log_success "PostgreSQL est en cours d'exécution"
else
    log_error "PostgreSQL n'est pas en cours d'exécution"
    exit 1
fi
echo ""

# 2. Vérifier la connexion
log_info "2. Vérification de la connexion..."
if docker compose exec -T postgres pg_isready -U "$DB_USER" -d "$DB_NAME" > /dev/null 2>&1; then
    log_success "Connexion à la base de données OK"
else
    log_error "Impossible de se connecter à la base de données"
    exit 1
fi
echo ""

# 3. Vérifier la structure
log_info "3. Vérification de la structure..."
table_count=$(docker compose exec -T postgres psql -U "$DB_USER" -d "$DB_NAME" -t -c "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = 'public' AND table_type = 'BASE TABLE';" | xargs)
view_count=$(docker compose exec -T postgres psql -U "$DB_USER" -d "$DB_NAME" -t -c "SELECT COUNT(*) FROM information_schema.views WHERE table_schema = 'public';" | xargs)

if [ "$table_count" -eq 13 ]; then
    log_success "13 tables trouvées (attendu: 13)"
else
    log_warning "$table_count tables trouvées (attendu: 13)"
fi

if [ "$view_count" -eq 4 ]; then
    log_success "4 vues trouvées (attendu: 4)"
else
    log_warning "$view_count vues trouvées (attendu: 4)"
fi
echo ""

# 4. Vérifier l'espace disque
log_info "4. Vérification de l'espace disque..."
db_size=$(docker compose exec -T postgres psql -U "$DB_USER" -d "$DB_NAME" -t -c "SELECT pg_size_pretty(pg_database_size('$DB_NAME'));" | xargs)
log_success "Taille de la base: $db_size"
echo ""

# 5. Vérifier les connexions actives
log_info "5. Vérification des connexions actives..."
active_connections=$(docker compose exec -T postgres psql -U "$DB_USER" -t -c "SELECT count(*) FROM pg_stat_activity WHERE datname = '$DB_NAME';" | xargs)
log_success "$active_connections connexion(s) active(s)"
echo ""

# 6. Vérifier les données
log_info "6. Vérification des données..."
supplier_count=$(docker compose exec -T postgres psql -U "$DB_USER" -d "$DB_NAME" -t -c "SELECT COUNT(*) FROM supplier;" | xargs)
order_count=$(docker compose exec -T postgres psql -U "$DB_USER" -d "$DB_NAME" -t -c "SELECT COUNT(*) FROM purchase_order;" | xargs)
invoice_count=$(docker compose exec -T postgres psql -U "$DB_USER" -d "$DB_NAME" -t -c "SELECT COUNT(*) FROM supplier_invoice;" | xargs)

echo "  Fournisseurs: $supplier_count"
echo "  Commandes: $order_count"
echo "  Factures: $invoice_count"
echo ""

# 7. Vérifier les backups
log_info "7. Vérification des backups..."
if [ -d "backups" ]; then
    backup_count=$(find backups -name "backup_*.dump*" -type f | wc -l)
    if [ "$backup_count" -gt 0 ]; then
        latest_backup=$(find backups -name "backup_*.dump*" -type f -printf "%T@ %p\n" | sort -rn | head -1 | cut -d' ' -f2)
        backup_age=$(( ($(date +%s) - $(stat -c %Y "$latest_backup")) / 86400 ))
        log_success "$backup_count backup(s) trouvé(s)"
        log_info "Dernier backup: $(basename "$latest_backup") (il y a $backup_age jour(s))"

        if [ "$backup_age" -gt 7 ]; then
            log_warning "Le dernier backup date de plus de 7 jours"
        fi
    else
        log_warning "Aucun backup trouvé"
    fi
else
    log_warning "Répertoire de backups non trouvé"
fi
echo ""

# 8. Vérifier les performances
log_info "8. Vérification des performances..."
slow_queries=$(docker compose exec -T postgres psql -U "$DB_USER" -d "$DB_NAME" -t -c "SELECT count(*) FROM pg_stat_activity WHERE state = 'active' AND (now() - query_start) > interval '5 seconds';" | xargs)
if [ "$slow_queries" -eq 0 ]; then
    log_success "Aucune requête lente détectée"
else
    log_warning "$slow_queries requête(s) lente(s) détectée(s)"
fi
echo ""

# Résumé
echo "============================================================"
echo " 📊 RÉSUMÉ"
echo "============================================================"
log_info "État global: $([ $? -eq 0 ] && echo "✓ HEALTHY" || echo "⚠ WARNING")"
echo ""
