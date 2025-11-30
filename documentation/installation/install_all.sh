#!/bin/bash

echo "========================================"
echo "Installation Système Suivi Commandes"
echo "========================================"
echo ""

# Couleurs
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Récupérer le répertoire du script
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
cd "$SCRIPT_DIR/../.."

# Vérification des prérequis
echo "[1/8] Vérification des prérequis..."
python3 documentation/installation/requirements_check.py
if [ $? -ne 0 ]; then
    echo ""
    echo -e "${RED}ERREUR: Prérequis non satisfaits${NC}"
    echo "Installez les composants manquants avant de continuer"
    exit 1
fi

# Demander confirmation
echo ""
echo "========================================"
echo "Cette installation va :"
echo "- Créer la base de données PostgreSQL"
echo "- Exécuter tous les scripts SQL"
echo "- Installer les dépendances Python"
echo "========================================"
echo ""
read -p "Continuer ? (o/N): " CONFIRM
if [[ ! "$CONFIRM" =~ ^[oO]$ ]]; then
    echo "Installation annulée"
    exit 0
fi

# Configuration PostgreSQL
export PGPASSWORD=admin
PGHOST=localhost
PGPORT=8932
PGUSER=postgres

# Installation base de données
echo ""
echo "[2/8] Création de la base de données PostgreSQL..."
psql -h $PGHOST -p $PGPORT -U $PGUSER -c "CREATE DATABASE suivi_commande WITH ENCODING 'UTF8';"
if [ $? -ne 0 ]; then
    echo -e "${YELLOW}ATTENTION: Base déjà existante ou erreur - on continue${NC}"
fi

# Exécution des scripts SQL
echo ""
echo "[3/8] Exécution des scripts SQL..."
cd database

for file in *.sql; do
    echo "   - $file"
    psql -h $PGHOST -p $PGPORT -U $PGUSER -d suivi_commande -f "$file"
    if [ $? -ne 0 ]; then
        echo -e "${RED}ERREUR lors de l'exécution de $file${NC}"
        exit 1
    fi
done

cd ..

# Installation Python
echo ""
echo "[4/8] Installation des dépendances Python..."

# Créer un environnement virtuel si nécessaire
if [ ! -d "python_scripts/venv" ]; then
    echo "   Création de l'environnement virtuel..."
    python3 -m venv python_scripts/venv
fi

# Activer l'environnement virtuel
source python_scripts/venv/bin/activate

# Installer les dépendances
pip install -r python_scripts/requirements.txt
if [ $? -ne 0 ]; then
    echo -e "${RED}ERREUR: Installation Python échouée${NC}"
    exit 1
fi

# Vérification des dossiers
echo ""
echo "[5/8] Création des dossiers nécessaires..."
mkdir -p attachments logs backups
echo -e "${GREEN}Dossiers créés${NC}"

# Test connexion base
echo ""
echo "[6/8] Test de connexion à la base..."
python3 -c "import psycopg2; conn = psycopg2.connect(host='localhost', port=8932, database='suivi_commande', user='postgres', password='admin'); print('✅ Connexion OK'); conn.close()"
if [ $? -ne 0 ]; then
    echo -e "${RED}ERREUR: Connexion à la base échouée${NC}"
    exit 1
fi

# Vérifier que n8n est installé
echo ""
echo "[7/8] Vérification de n8n..."
if ! command -v n8n &> /dev/null; then
    echo ""
    echo -e "${YELLOW}ATTENTION: n8n n'est pas installé${NC}"
    echo "Installez-le avec: sudo npm install -g n8n"
    echo ""
    read -p "Installer n8n maintenant ? (o/N): " INSTALL_N8N
    if [[ "$INSTALL_N8N" =~ ^[oO]$ ]]; then
        sudo npm install -g n8n
    fi
else
    n8n --version
fi

# Configuration du service systemd (optionnel)
echo ""
read -p "Configurer n8n comme service systemd ? (o/N): " SETUP_SERVICE
if [[ "$SETUP_SERVICE" =~ ^[oO]$ ]]; then
    echo "   Création du service systemd..."
    sudo tee /etc/systemd/system/n8n.service > /dev/null <<EOF
[Unit]
Description=n8n - Workflow Automation
After=network.target postgresql.service

[Service]
Type=simple
User=$USER
WorkingDirectory=$(pwd)
ExecStart=$(which n8n)
Restart=on-failure
Environment="N8N_PORT=5678"
Environment="N8N_PROTOCOL=http"
Environment="N8N_HOST=localhost"

[Install]
WantedBy=multi-user.target
EOF

    sudo systemctl daemon-reload
    sudo systemctl enable n8n

    echo -e "${GREEN}   Service configuré${NC}"
    echo "   Démarrez-le avec: sudo systemctl start n8n"
fi

# Résumé
echo ""
echo "[8/8] Installation terminée !"
echo ""
echo "========================================"
echo "PROCHAINES ÉTAPES:"
echo "========================================"
echo ""
echo "1. Démarrer n8n :"
if [[ "$SETUP_SERVICE" =~ ^[oO]$ ]]; then
    echo "   sudo systemctl start n8n"
else
    echo "   n8n"
fi
echo ""
echo "2. Ouvrir l'interface :"
echo "   http://localhost:5678"
echo ""
echo "3. Importer les workflows :"
echo "   - Aller dans Workflows > Import from File"
echo "   - Importer depuis n8n_workflows/"
echo ""
echo "4. Configurer Gmail OAuth2 :"
echo "   - Credentials > Add Credential"
echo "   - Choisir Gmail OAuth2"
echo "   - Suivre la documentation"
echo ""
echo "5. Activer le workflow principal :"
echo "   - 01_email_processing"
echo ""
echo "6. Consulter la documentation :"
echo "   - documentation/user_guide/USER_MANUAL.md"
echo "   - documentation/user_guide/CONFIGURATION.md"
echo ""
echo "========================================"
echo ""

# Nettoyer
unset PGPASSWORD
