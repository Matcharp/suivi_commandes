#!/bin/bash

# =============================================================================
# SCRIPT DE SAUVEGARDE AUTOMATIQUE
# Système de Suivi des Commandes Fournisseurs
# =============================================================================
#
# Ce script effectue des sauvegardes automatiques de la base de données
#
# Usage:
#   ./scripts/backup.sh [OPTIONS]
#
# Options:
#   -c, --compress    Compresser le backup
#   -r, --retention   Nombre de jours de rétention (défaut: 30)
#   -h, --help        Afficher l'aide
#
# Crontab example (backup quotidien à 2h du matin):
#   0 2 * * * /opt/suivi_commandes/scripts/backup.sh -c
#
# =============================================================================

set -e  # Arrêter en cas d'erreur

# Couleurs pour l'affichage
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Configuration par défaut
COMPRESS=false
RETENTION_DAYS=30
BACKUP_DIR="./backups"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)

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
Usage: $0 [OPTIONS]

Effectue une sauvegarde de la base de données PostgreSQL

OPTIONS:
    -c, --compress      Compresser le backup avec gzip
    -r, --retention N   Nombre de jours de rétention (défaut: 30)
    -h, --help          Afficher cette aide

EXAMPLES:
    $0                          # Backup simple
    $0 -c                       # Backup compressé
    $0 -c -r 60                 # Backup compressé avec rétention de 60 jours

EOF
}

# Parser les arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        -c|--compress)
            COMPRESS=true
            shift
            ;;
        -r|--retention)
            RETENTION_DAYS="$2"
            shift 2
            ;;
        -h|--help)
            show_help
            exit 0
            ;;
        *)
            log_error "Option inconnue: $1"
            show_help
            exit 1
            ;;
    esac
done

# Fonction pour vérifier Docker
check_docker() {
    if ! docker compose ps postgres | grep -q "Up"; then
        log_error "Le conteneur PostgreSQL n'est pas en cours d'exécution"
        log_info "Démarrer avec: docker compose up -d postgres"
        exit 1
    fi
}

# Fonction pour créer le répertoire de backup
prepare_backup_directory() {
    mkdir -p "$BACKUP_DIR"

    if [ ! -w "$BACKUP_DIR" ]; then
        log_error "Pas de permission d'écriture dans $BACKUP_DIR"
        exit 1
    fi
}

# Fonction pour effectuer le backup
perform_backup() {
    local backup_file="${BACKUP_DIR}/backup_${TIMESTAMP}.dump"

    log_info "Démarrage du backup de la base '$DB_NAME'..."

    # Créer le backup
    if docker compose exec -T postgres pg_dump -U "$DB_USER" -d "$DB_NAME" -F c > "$backup_file"; then
        local size=$(du -h "$backup_file" | cut -f1)
        log_success "Backup créé: $backup_file ($size)"

        # Compresser si demandé
        if [ "$COMPRESS" = true ]; then
            log_info "Compression du backup..."
            gzip "$backup_file"
            backup_file="${backup_file}.gz"
            size=$(du -h "$backup_file" | cut -f1)
            log_success "Backup compressé: $backup_file ($size)"
        fi

        # Vérifier l'intégrité
        if [ "$COMPRESS" = true ]; then
            if gzip -t "$backup_file" 2>/dev/null; then
                log_success "Vérification d'intégrité: OK"
            else
                log_error "Vérification d'intégrité: ÉCHEC"
                exit 1
            fi
        fi
    else
        log_error "Échec de la création du backup"
        exit 1
    fi
}

# Fonction pour nettoyer les anciens backups
cleanup_old_backups() {
    log_info "Nettoyage des backups de plus de $RETENTION_DAYS jours..."

    local deleted_count=0

    # Supprimer les fichiers .dump anciens
    while IFS= read -r -d '' file; do
        rm -f "$file"
        ((deleted_count++))
        log_info "  Supprimé: $(basename "$file")"
    done < <(find "$BACKUP_DIR" -name "backup_*.dump" -type f -mtime +$RETENTION_DAYS -print0)

    # Supprimer les fichiers .dump.gz anciens
    while IFS= read -r -d '' file; do
        rm -f "$file"
        ((deleted_count++))
        log_info "  Supprimé: $(basename "$file")"
    done < <(find "$BACKUP_DIR" -name "backup_*.dump.gz" -type f -mtime +$RETENTION_DAYS -print0)

    if [ $deleted_count -gt 0 ]; then
        log_success "$deleted_count ancien(s) backup(s) supprimé(s)"
    else
        log_info "Aucun ancien backup à supprimer"
    fi
}

# Fonction pour afficher les statistiques
show_statistics() {
    log_info "Statistiques des backups:"

    local total_backups=$(find "$BACKUP_DIR" -name "backup_*.dump*" -type f | wc -l)
    local total_size=$(du -sh "$BACKUP_DIR" | cut -f1)

    echo "  Nombre de backups: $total_backups"
    echo "  Taille totale: $total_size"
    echo "  Répertoire: $BACKUP_DIR"

    # Afficher les 5 derniers backups
    echo ""
    log_info "Derniers backups:"
    find "$BACKUP_DIR" -name "backup_*.dump*" -type f -printf "%T@ %p\n" | \
        sort -rn | \
        head -5 | \
        while read timestamp file; do
            local date=$(date -d "@${timestamp}" "+%Y-%m-%d %H:%M:%S")
            local size=$(du -h "$file" | cut -f1)
            echo "  $date - $(basename "$file") ($size)"
        done
}

# Fonction pour envoyer une notification (optionnel)
send_notification() {
    local status=$1
    local message=$2

    # Si ALERT_EMAIL est configuré, envoyer un email
    if [ -n "${ALERT_EMAIL:-}" ]; then
        echo "$message" | mail -s "Backup DB Suivi Commandes - $status" "$ALERT_EMAIL" || true
    fi
}

# =============================================================================
# PROGRAMME PRINCIPAL
# =============================================================================

main() {
    echo "============================================================"
    echo " 💾 BACKUP AUTOMATIQUE"
    echo " Système de Suivi des Commandes Fournisseurs"
    echo "============================================================"
    echo ""

    check_docker
    prepare_backup_directory

    # Effectuer le backup
    if perform_backup; then
        cleanup_old_backups
        show_statistics
        send_notification "SUCCESS" "Backup effectué avec succès"

        echo ""
        log_success "Backup terminé avec succès"
        exit 0
    else
        send_notification "ERROR" "Échec du backup"
        log_error "Échec du backup"
        exit 1
    fi
}

# Exécuter le programme principal
main "$@"
