#!/bin/bash

# =============================================================================
# SCRIPT DE RESTAURATION
# Système de Suivi des Commandes Fournisseurs
# =============================================================================
#
# Ce script restaure une sauvegarde de la base de données
#
# Usage:
#   ./scripts/restore.sh <backup_file>
#
# Example:
#   ./scripts/restore.sh backups/backup_20250130_020000.dump
#   ./scripts/restore.sh backups/backup_20250130_020000.dump.gz
#
# =============================================================================

set -e  # Arrêter en cas d'erreur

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
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Fonction d'aide
show_help() {
    cat << EOF
Usage: $0 <backup_file>

Restaure une sauvegarde de la base de données PostgreSQL

ARGUMENTS:
    backup_file    Chemin vers le fichier de sauvegarde (.dump ou .dump.gz)

EXAMPLES:
    $0 backups/backup_20250130_020000.dump
    $0 backups/backup_20250130_020000.dump.gz

NOTES:
    - La restauration écrase toutes les données existantes
    - Un backup automatique est créé avant la restauration
    - Vous serez invité à confirmer l'opération

EOF
}

# Vérifier les arguments
if [ $# -eq 0 ]; then
    log_error "Aucun fichier de backup spécifié"
    show_help
    exit 1
fi

BACKUP_FILE=$1

# Vérifier que le fichier existe
if [ ! -f "$BACKUP_FILE" ]; then
    log_error "Le fichier '$BACKUP_FILE' n'existe pas"
    exit 1
fi

# Fonction pour vérifier Docker
check_docker() {
    if ! docker compose ps postgres | grep -q "Up"; then
        log_error "Le conteneur PostgreSQL n'est pas en cours d'exécution"
        log_info "Démarrer avec: docker compose up -d postgres"
        exit 1
    fi
}

# Fonction pour créer un backup de sécurité
create_safety_backup() {
    local safety_backup="backups/pre_restore_backup_$(date +%Y%m%d_%H%M%S).dump"

    log_info "Création d'un backup de sécurité avant restauration..."

    mkdir -p backups

    if docker compose exec -T postgres pg_dump -U "$DB_USER" -d "$DB_NAME" -F c > "$safety_backup" 2>/dev/null; then
        local size=$(du -h "$safety_backup" | cut -f1)
        log_success "Backup de sécurité créé: $safety_backup ($size)"
        echo ""
    else
        log_warning "Impossible de créer un backup de sécurité (la base n'existe peut-être pas encore)"
        echo ""
    fi
}

# Fonction pour décompresser si nécessaire
prepare_backup_file() {
    if [[ "$BACKUP_FILE" == *.gz ]]; then
        log_info "Décompression du backup..."

        local temp_file=$(mktemp)
        gunzip -c "$BACKUP_FILE" > "$temp_file"

        log_success "Backup décompressé"
        echo "$temp_file"
    else
        echo "$BACKUP_FILE"
    fi
}

# Fonction pour restaurer
perform_restore() {
    local restore_file=$1

    log_info "Restauration de la base '$DB_NAME' depuis '$BACKUP_FILE'..."

    # Afficher la taille du fichier
    local size=$(du -h "$BACKUP_FILE" | cut -f1)
    log_info "Taille du backup: $size"

    # Demander confirmation
    echo ""
    log_warning "⚠️  ATTENTION: Cette opération va ÉCRASER toutes les données actuelles!"
    read -p "Voulez-vous vraiment continuer ? (yes/NO) " -r
    echo ""

    if [[ ! $REPLY == "yes" ]]; then
        log_info "Restauration annulée"
        exit 0
    fi

    # Restaurer
    if cat "$restore_file" | docker compose exec -T postgres pg_restore -U "$DB_USER" -d "$DB_NAME" -c --if-exists 2>&1 | grep -v "^$" | grep -v "WARNING"; then
        log_success "Restauration terminée"
    else
        log_error "Erreurs lors de la restauration (vérifier les logs ci-dessus)"
        log_info "La restauration peut avoir partiellement réussi"
    fi
}

# Fonction pour vérifier la restauration
verify_restore() {
    log_info "Vérification de la restauration..."

    # Compter les tables
    local table_count=$(docker compose exec -T postgres psql -U "$DB_USER" -d "$DB_NAME" -t -c "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = 'public' AND table_type = 'BASE TABLE';" | xargs)

    # Compter les vues
    local view_count=$(docker compose exec -T postgres psql -U "$DB_USER" -d "$DB_NAME" -t -c "SELECT COUNT(*) FROM information_schema.views WHERE table_schema = 'public';" | xargs)

    # Compter quelques enregistrements
    local supplier_count=$(docker compose exec -T postgres psql -U "$DB_USER" -d "$DB_NAME" -t -c "SELECT COUNT(*) FROM supplier;" 2>/dev/null | xargs || echo "0")
    local order_count=$(docker compose exec -T postgres psql -U "$DB_USER" -d "$DB_NAME" -t -c "SELECT COUNT(*) FROM purchase_order;" 2>/dev/null | xargs || echo "0")

    echo ""
    log_info "Résultats de la vérification:"
    echo "  Tables: $table_count"
    echo "  Vues: $view_count"
    echo "  Fournisseurs: $supplier_count"
    echo "  Commandes: $order_count"
    echo ""

    if [ "$table_count" -gt "0" ]; then
        log_success "Restauration vérifiée avec succès"
    else
        log_error "Aucune table trouvée après restauration"
        exit 1
    fi
}

# Fonction pour nettoyer les fichiers temporaires
cleanup() {
    if [ -n "${temp_file:-}" ] && [ -f "$temp_file" ]; then
        rm -f "$temp_file"
    fi
}

# =============================================================================
# PROGRAMME PRINCIPAL
# =============================================================================

main() {
    echo "============================================================"
    echo " 🔄 RESTAURATION DE LA BASE DE DONNÉES"
    echo " Système de Suivi des Commandes Fournisseurs"
    echo "============================================================"
    echo ""

    # Piège pour nettoyer les fichiers temporaires
    trap cleanup EXIT

    check_docker
    create_safety_backup

    # Préparer le fichier de backup
    local restore_file=$(prepare_backup_file)
    temp_file=$restore_file

    # Restaurer
    perform_restore "$restore_file"

    # Vérifier
    verify_restore

    echo "============================================================"
    echo " ✅ RESTAURATION TERMINÉE"
    echo "============================================================"
    echo ""
    log_info "La base de données a été restaurée depuis: $BACKUP_FILE"
    echo ""
}

# Exécuter le programme principal
main "$@"
