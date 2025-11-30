#!/bin/bash

# ====================================================
# Script pour exécuter tous les tests - Linux
# ====================================================

# Couleurs
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[94m'
NC='\033[0m' # No Color

echo "===================================================="
echo "Exécution de la Suite de Tests Complète"
echo "===================================================="
echo ""

# Se placer à la racine du projet
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
cd "$SCRIPT_DIR/../.."

# Afficher l'environnement
echo "Environnement:"
echo "--------------"
python3 --version
psql --version | head -n 1
echo ""

# Demander confirmation
read -p "Exécuter tous les tests ? (o/N): " CONFIRM
if [[ ! "$CONFIRM" =~ ^[oO]$ ]]; then
    echo "Tests annulés"
    exit 0
fi
echo ""

# ====================================================
# 1. Vérification des prérequis
# ====================================================

echo -e "${BLUE}[1/4] Vérification des prérequis...${NC}"
echo "===================================================="
python3 documentation/installation/requirements_check.py
if [ $? -ne 0 ]; then
    echo ""
    echo -e "${YELLOW}ATTENTION: Certains prérequis manquent${NC}"
    echo "Les tests peuvent échouer"
    echo ""
    read -p "Continuer quand même ? (o/N): " CONTINUE
    if [[ ! "$CONTINUE" =~ ^[oO]$ ]]; then
        exit 1
    fi
fi
echo ""

# ====================================================
# 2. Tests end-to-end
# ====================================================

echo -e "${BLUE}[2/4] Exécution des tests end-to-end...${NC}"
echo "===================================================="
python3 documentation/testing/test_end_to_end.py
TEST_RESULT=$?
echo ""

# ====================================================
# 3. Monitoring
# ====================================================

echo -e "${BLUE}[3/4] Vérification de l'état du système...${NC}"
echo "===================================================="
python3 documentation/maintenance/monitor.py
echo ""

# ====================================================
# 4. Backup de test
# ====================================================

echo -e "${BLUE}[4/4] Test de backup...${NC}"
echo "===================================================="
bash documentation/maintenance/backup_database.sh
echo ""

# ====================================================
# Résumé
# ====================================================

echo "===================================================="
echo "RÉSUMÉ"
echo "===================================================="
echo ""

if [ $TEST_RESULT -eq 0 ]; then
    echo -e "${GREEN}[OK] Tous les tests sont passés !${NC}"
    echo ""
    echo "Le système est prêt à être utilisé."
    echo ""
    echo "Prochaines étapes:"
    echo "1. Démarrer n8n: n8n"
    echo "2. Ouvrir http://localhost:5678"
    echo "3. Importer les workflows depuis n8n_workflows/"
    echo "4. Configurer Gmail OAuth2"
    echo "5. Activer le workflow principal"
else
    echo -e "${YELLOW}[ATTENTION] Certains tests ont échoué${NC}"
    echo ""
    echo "Consultez les erreurs ci-dessus"
    echo "Documentation:"
    echo "- documentation/user_guide/TROUBLESHOOTING.md"
    echo "- documentation/installation/INSTALL_LINUX.md"
fi

echo ""
echo "===================================================="

exit $TEST_RESULT
