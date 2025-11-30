#!/bin/bash

# ===========================================
# Script de Sauvegarde PostgreSQL - Linux
# ===========================================

# Configuration
PGHOST="localhost"
PGPORT="8932"
PGDATABASE="suivi_commande"
PGUSER="postgres"
export PGPASSWORD="admin"

# Couleurs
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Dossier de backup
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
PROJECT_DIR="$SCRIPT_DIR/../.."
BACKUP_DIR="$PROJECT_DIR/backups"

# Nom du fichier avec date et heure
BACKUP_FILE="$BACKUP_DIR/backup_$(date +%Y%m%d_%H%M%S).dump"

# Créer le dossier si nécessaire
if [ ! -d "$BACKUP_DIR" ]; then
    echo "Création du dossier de backup : $BACKUP_DIR"
    mkdir -p "$BACKUP_DIR"
fi

# Affichage
echo "========================================"
echo "Sauvegarde de la base suivi_commande"
echo "========================================"
echo "Date : $(date)"
echo "Fichier : $BACKUP_FILE"
echo "========================================"
echo ""

# Backup
echo "[1/3] Exécution de pg_dump..."
pg_dump -h $PGHOST -p $PGPORT -U $PGUSER -d $PGDATABASE -F c -f "$BACKUP_FILE"

if [ $? -eq 0 ]; then
    echo -e "${GREEN}[OK] Sauvegarde réussie !${NC}"
    echo ""

    # Afficher la taille
    SIZE=$(du -h "$BACKUP_FILE" | cut -f1)
    echo "Taille : $SIZE"
    echo ""

    # Nettoyage (garder 30 jours)
    echo "[2/3] Nettoyage des anciens backups (> 30 jours)..."
    DELETED=$(find "$BACKUP_DIR" -name "*.dump" -mtime +30 -delete -print)
    if [ -z "$DELETED" ]; then
        echo "Aucun ancien backup à supprimer"
    else
        echo "$DELETED" | while read file; do
            echo "Suppression : $file"
        done
    fi
    echo ""

    # Vérification de l'intégrité
    echo "[3/3] Vérification de l'intégrité..."
    pg_restore -l "$BACKUP_FILE" > /dev/null 2>&1
    if [ $? -eq 0 ]; then
        echo -e "${GREEN}[OK] Backup intègre et valide${NC}"
    else
        echo -e "${RED}[ERREUR] Backup potentiellement corrompu !${NC}"
    fi
    echo ""

    echo "========================================"
    echo -e "${GREEN}Sauvegarde terminée avec succès${NC}"
    echo "========================================"

    # Log
    echo "$(date): Backup réussi - $BACKUP_FILE" >> "$PROJECT_DIR/logs/backup.log"

else
    echo ""
    echo "========================================"
    echo -e "${RED}[ERREUR] La sauvegarde a échoué !${NC}"
    echo "========================================"
    echo ""
    echo "Vérifications :"
    echo "- PostgreSQL est-il démarré ? (sudo systemctl status postgresql)"
    echo "- Le port 8932 est-il correct ?"
    echo "- Le mot de passe est-il correct ?"
    echo "- L'espace disque est-il suffisant ? (df -h)"
    echo ""

    # Log erreur
    echo "$(date): Backup échoué" >> "$PROJECT_DIR/logs/backup.log"

    exit 1
fi

# Nettoyer
unset PGPASSWORD

exit 0
