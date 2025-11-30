"""
Vérification des prérequis système
Usage: python requirements_check.py
"""
import sys
import subprocess
import platform
import socket

def check_python_version():
    """Vérifier la version Python"""
    version = sys.version_info
    if version.major < 3 or (version.major == 3 and version.minor < 9):
        print("❌ Python 3.9+ requis (actuellement {}.{})".format(version.major, version.minor))
        return False
    print("✅ Python {}.{}.{}".format(version.major, version.minor, version.micro))
    return True

def check_command(command, name, version_flag='--version'):
    """Vérifier qu'une commande est disponible"""
    try:
        result = subprocess.run(
            [command, version_flag],
            capture_output=True,
            text=True,
            timeout=5
        )
        if result.returncode == 0:
            version = result.stdout.split('\n')[0][:60]
            print(f"✅ {name} installé: {version}")
            return True
        else:
            print(f"❌ {name} non trouvé")
            return False
    except FileNotFoundError:
        print(f"❌ {name} non trouvé")
        return False
    except Exception as e:
        print(f"❌ {name} erreur: {e}")
        return False

def check_port(port, name):
    """Vérifier qu'un port est disponible"""
    sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    sock.settimeout(1)
    try:
        sock.bind(('localhost', port))
        sock.close()
        print(f"✅ Port {port} ({name}) disponible")
        return True
    except:
        print(f"⚠️  Port {port} ({name}) déjà utilisé (peut-être déjà installé)")
        return True  # Peut être déjà installé, on ne bloque pas

def check_postgresql():
    """Vérifier PostgreSQL et la connexion"""
    if not check_command('psql', 'PostgreSQL'):
        return False

    # Tenter une connexion
    try:
        result = subprocess.run(
            ['psql', '-h', 'localhost', '-p', '8932', '-U', 'postgres', '-c', 'SELECT version();'],
            capture_output=True,
            text=True,
            timeout=5,
            env={'PGPASSWORD': 'admin'}
        )
        if result.returncode == 0:
            print("✅ Connexion PostgreSQL réussie (port 8932)")
            return True
        else:
            print("⚠️  PostgreSQL installé mais connexion échouée")
            print("   Vérifiez le service PostgreSQL et le mot de passe")
            return True  # On ne bloque pas
    except:
        print("⚠️  Impossible de tester la connexion PostgreSQL")
        return True

def check_python_packages():
    """Vérifier les packages Python critiques"""
    packages = {
        'psycopg2': 'psycopg2-binary',
        'pdfplumber': 'pdfplumber',
        'pytesseract': 'pytesseract',
        'PIL': 'Pillow'
    }

    all_ok = True
    for module, package in packages.items():
        try:
            __import__(module)
            print(f"✅ Package Python {package} installé")
        except ImportError:
            print(f"⚠️  Package Python {package} manquant")
            print(f"   Installez avec: pip install {package}")
            all_ok = False

    return all_ok

def check_tesseract():
    """Vérifier Tesseract OCR"""
    if platform.system() == 'Windows':
        # Sur Windows, vérifier le chemin par défaut
        import os
        tess_path = r'C:\Program Files\Tesseract-OCR\tesseract.exe'
        if os.path.exists(tess_path):
            print(f"✅ Tesseract installé: {tess_path}")
            return True
        else:
            print("❌ Tesseract non trouvé")
            print("   Téléchargez depuis: https://github.com/UB-Mannheim/tesseract/wiki")
            return False
    else:
        return check_command('tesseract', 'Tesseract OCR')

def check_database_exists():
    """Vérifier si la base suivi_commande existe"""
    try:
        result = subprocess.run(
            ['psql', '-h', 'localhost', '-p', '8932', '-U', 'postgres', '-lqt'],
            capture_output=True,
            text=True,
            timeout=5,
            env={'PGPASSWORD': 'admin'}
        )
        if result.returncode == 0:
            if 'suivi_commande' in result.stdout:
                print("✅ Base de données 'suivi_commande' existe")
                return True
            else:
                print("⚠️  Base de données 'suivi_commande' n'existe pas encore")
                print("   Elle sera créée lors de l'installation")
                return True
    except:
        pass
    return True

def main():
    """Fonction principale"""
    print("=" * 60)
    print("Vérification des Prérequis - Système Suivi Commandes")
    print("=" * 60)
    print(f"Plateforme: {platform.system()} {platform.release()}")
    print(f"Architecture: {platform.machine()}")
    print()

    checks = []

    print("--- Composants Système ---")
    checks.append(check_python_version())
    checks.append(check_postgresql())

    print("\n--- Node.js et n8n ---")
    checks.append(check_command('node', 'Node.js', '-v'))
    checks.append(check_command('npm', 'npm', '-v'))
    n8n_installed = check_command('n8n', 'n8n', '--version')
    if not n8n_installed:
        print("   n8n peut être installé avec: npm install -g n8n")
        # On ne bloque pas si n8n n'est pas installé

    print("\n--- OCR ---")
    checks.append(check_tesseract())

    print("\n--- Ports ---")
    checks.append(check_port(8932, 'PostgreSQL'))
    checks.append(check_port(5678, 'n8n'))

    print("\n--- Base de Données ---")
    check_database_exists()

    print("\n--- Packages Python ---")
    packages_ok = check_python_packages()
    if not packages_ok:
        print("   Installez tous les packages avec:")
        print("   pip install -r python_scripts/requirements.txt")

    print()
    print("=" * 60)

    # Ne compter que les checks critiques
    critical_checks = checks[:5]  # Python, PostgreSQL, Node, npm, Tesseract

    if all(critical_checks):
        print("✅ Tous les prérequis critiques sont satisfaits !")
        print("=" * 60)
        print()
        print("Prochaines étapes:")
        print("1. Installer les packages Python: pip install -r python_scripts/requirements.txt")
        print("2. Installer n8n (si pas déjà fait): npm install -g n8n")
        print("3. Créer la base de données (voir INSTALL_*.md)")
        print("4. Lancer n8n: n8n")
        return 0
    else:
        print("❌ Certains prérequis critiques manquent")
        print("=" * 60)
        print()
        print("Installez les éléments manquants :")
        print("- Python 3.9+ : https://www.python.org/")
        print("- PostgreSQL 14+ : https://www.postgresql.org/")
        print("- Node.js 18+ : https://nodejs.org/")
        print("- Tesseract OCR : https://github.com/tesseract-ocr/tesseract")
        return 1

if __name__ == "__main__":
    sys.exit(main())
