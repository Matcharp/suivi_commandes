#!/bin/bash

# =============================================================================
# SCRIPT DE DÉPLOIEMENT EN PRODUCTION
# Système de Suivi des Commandes Fournisseurs
# =============================================================================
#
# Ce script déploie automatiquement la base de données PostgreSQL en production
#
# Usage:
#   ./scripts/deploy_production.sh
#
# =============================================================================

set -e  # Arrêter en cas d'erreur
set -u  # Erreur si variable non définie

# Couleurs pour l'affichage
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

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

# Fonction pour afficher le banner
show_banner() {
    echo "============================================================"
    echo " 🚀 DÉPLOIEMENT EN PRODUCTION"
    echo " Système de Suivi des Commandes Fournisseurs"
    echo "============================================================"
    echo ""
}

# Fonction pour vérifier les prérequis
check_prerequisites() {
    log_info "Vérification des prérequis..."

    # Vérifier Docker
    if ! command -v docker &> /dev/null; then
        log_error "Docker n'est pas installé"
        exit 1
    fi
    log_success "Docker est installé"

    # Vérifier Docker Compose
    if ! docker compose version &> /dev/null; then
        log_error "Docker Compose n'est pas installé"
        exit 1
    fi
    log_success "Docker Compose est installé"

    # Vérifier l'existence du fichier .env
    if [ ! -f .env ]; then
        log_error "Le fichier .env n'existe pas"
        log_info "Copier .env.example en .env et configurer les variables"
        log_info "  cp .env.example .env"
        log_info "  nano .env"
        exit 1
    fi
    log_success "Fichier .env trouvé"

    # Vérifier que les mots de passe ont été changés
    if grep -q "CHANGEZ_MOI_EN_PRODUCTION" .env; then
        log_error "Les mots de passe par défaut n'ont pas été changés dans .env"
        log_info "Éditer le fichier .env et remplacer tous les 'CHANGEZ_MOI_EN_PRODUCTION'"
        exit 1
    fi
    log_success "Les mots de passe ont été configurés"

    echo ""
}

# Fonction pour créer les répertoires nécessaires
create_directories() {
    log_info "Création des répertoires nécessaires..."

    mkdir -p backups
    mkdir -p logs
    mkdir -p config

    log_success "Répertoires créés"
    echo ""
}

# Fonction pour arrêter les conteneurs existants
stop_existing_containers() {
    log_info "Arrêt des conteneurs existants (si présents)..."

    if docker compose ps | grep -q "suivi_commandes"; then
        docker compose down
        log_success "Conteneurs arrêtés"
    else
        log_info "Aucun conteneur en cours d'exécution"
    fi

    echo ""
}

# Fonction pour démarrer la base de données
start_database() {
    log_info "Démarrage de PostgreSQL..."

    # Démarrer en arrière-plan
    docker compose up -d postgres

    log_success "PostgreSQL démarré"
    echo ""
}

# Fonction pour attendre que la base soit prête
wait_for_database() {
    log_info "Attente du démarrage de PostgreSQL..."

    local max_attempts=30
    local attempt=1

    while [ $attempt -le $max_attempts ]; do
        if docker compose exec -T postgres pg_isready -U postgres > /dev/null 2>&1; then
            log_success "PostgreSQL est prêt"
            echo ""
            return 0
        fi

        echo -n "."
        sleep 2
        ((attempt++))
    done

    log_error "PostgreSQL n'a pas démarré dans le temps imparti"
    exit 1
}

# Fonction pour initialiser la base de données
initialize_database() {
    log_info "Vérification de l'initialisation de la base de données..."

    # Vérifier si les tables existent déjà
    local table_count=$(docker compose exec -T postgres psql -U postgres -d suivi_commande -t -c "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = 'public';" 2>/dev/null | xargs || echo "0")

    if [ "$table_count" -gt "0" ]; then
        log_warning "La base de données contient déjà $table_count tables"
        read -p "Voulez-vous réinitialiser la base de données ? (y/N) " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            log_info "Réinitialisation de la base de données..."
            docker compose exec -T postgres psql -U postgres -d suivi_commande -f /docker-entrypoint-initdb.d/99_rollback.sql || true
        else
            log_info "Conservation de la base de données existante"
            return 0
        fi
    fi

    log_info "Exécution des scripts SQL..."

    # Exécuter les scripts dans l'ordre
    local scripts=(
        "01_create_schema.sql"
        "02_create_tables_reference.sql"
        "03_create_tables_transactions.sql"
        "04_create_tables_communication.sql"
        "05_create_indexes.sql"
        "06_create_views.sql"
    )

    for script in "${scripts[@]}"; do
        log_info "  - $script"
        docker compose exec -T postgres psql -U postgres -d suivi_commande -f "/docker-entrypoint-initdb.d/$script"
    done

    log_success "Base de données initialisée"
    echo ""
}

# Fonction pour charger les données de référence
load_reference_data() {
    log_info "Chargement des données de référence..."

    read -p "Voulez-vous charger les fournisseurs de référence ? (Y/n) " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Nn]$ ]]; then
        docker compose exec -T postgres psql -U postgres -d suivi_commande -f /docker-entrypoint-initdb.d/07_seed_suppliers.sql
        log_success "Fournisseurs chargés"
    fi

    echo ""
}

# Fonction pour afficher le statut
show_status() {
    log_info "Statut du déploiement:"
    echo ""

    # Afficher les conteneurs en cours d'exécution
    docker compose ps

    echo ""

    # Afficher les informations de connexion
    log_info "Informations de connexion:"
    echo "  Host:     localhost"
    echo "  Port:     $(grep POSTGRES_PORT .env | cut -d'=' -f2 || echo '5432')"
    echo "  Database: $(grep POSTGRES_DB .env | cut -d'=' -f2 || echo 'suivi_commande')"
    echo "  User:     $(grep POSTGRES_USER .env | cut -d'=' -f2 || echo 'postgres')"
    echo ""

    # Compter les tables et vues
    local table_count=$(docker compose exec -T postgres psql -U postgres -d suivi_commande -t -c "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = 'public' AND table_type = 'BASE TABLE';" | xargs)
    local view_count=$(docker compose exec -T postgres psql -U postgres -d suivi_commande -t -c "SELECT COUNT(*) FROM information_schema.views WHERE table_schema = 'public';" | xargs)

    log_success "Base de données créée avec $table_count tables et $view_count vues"
    echo ""
}

# Fonction pour créer un backup initial
create_initial_backup() {
    log_info "Création d'un backup initial..."

    local backup_file="backups/initial_backup_$(date +%Y%m%d_%H%M%S).dump"

    docker compose exec -T postgres pg_dump -U postgres -d suivi_commande -F c > "$backup_file"

    log_success "Backup initial créé: $backup_file"
    echo ""
}

# Fonction pour afficher les prochaines étapes
show_next_steps() {
    echo "============================================================"
    echo " ✅ DÉPLOIEMENT TERMINÉ AVEC SUCCÈS"
    echo "============================================================"
    echo ""
    log_info "Prochaines étapes:"
    echo ""
    echo "  1. Tester la connexion:"
    echo "     docker compose exec postgres psql -U postgres -d suivi_commande"
    echo ""
    echo "  2. Vérifier les tables:"
    echo "     docker compose exec postgres psql -U postgres -d suivi_commande -c '\\dt'"
    echo ""
    echo "  3. Configurer les sauvegardes automatiques:"
    echo "     crontab -e"
    echo "     # Ajouter: 0 2 * * * /opt/suivi_commandes/scripts/backup.sh"
    echo ""
    echo "  4. Configurer le monitoring (optionnel)"
    echo ""
    echo "  5. Démarrer PgAdmin (optionnel):"
    echo "     docker compose --profile admin up -d pgadmin"
    echo ""
    log_warning "N'oubliez pas de sécuriser votre installation (firewall, SSL, etc.)"
    echo ""
}

# =============================================================================
# PROGRAMME PRINCIPAL
# =============================================================================

main() {
    show_banner
    check_prerequisites
    create_directories
    stop_existing_containers
    start_database
    wait_for_database
    initialize_database
    load_reference_data
    show_status
    create_initial_backup
    show_next_steps
}

# Exécuter le programme principal
main "$@"
