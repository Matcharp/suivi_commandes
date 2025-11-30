"""
Tests End-to-End du système complet
Exécute une batterie de tests pour vérifier l'installation

Usage: python documentation/testing/test_end_to_end.py
"""
import sys
import os
import subprocess
import psycopg2
import time
from datetime import datetime

# Configuration
DB_CONFIG = {
    'host': 'localhost',
    'port': 8932,
    'database': 'suivi_commande',
    'user': 'postgres',
    'password': 'admin'
}

# Couleurs pour l'affichage
class Colors:
    GREEN = '\033[92m'
    RED = '\033[91m'
    YELLOW = '\033[93m'
    BLUE = '\033[94m'
    END = '\033[0m'

def print_test(test_num, test_name):
    """Afficher le début d'un test"""
    print(f"\n[Test {test_num}] {test_name}...")

def print_success(message):
    """Afficher un message de succès"""
    print(f"  {Colors.GREEN}✅ {message}{Colors.END}")

def print_error(message):
    """Afficher un message d'erreur"""
    print(f"  {Colors.RED}❌ {message}{Colors.END}")

def print_warning(message):
    """Afficher un avertissement"""
    print(f"  {Colors.YELLOW}⚠️  {message}{Colors.END}")

def get_db_connection():
    """Créer une connexion à la base"""
    try:
        return psycopg2.connect(**DB_CONFIG)
    except Exception as e:
        return None

# ============================================
# TESTS UNITAIRES
# ============================================

def test_1_database_connection():
    """Test 1: Connexion à la base de données"""
    print_test(1, "Connexion PostgreSQL")
    try:
        conn = get_db_connection()
        if not conn:
            print_error("Connexion impossible")
            return False

        cur = conn.cursor()
        cur.execute("SELECT version();")
        version = cur.fetchone()[0]
        cur.close()
        conn.close()

        print_success("Connexion réussie")
        print(f"    Version: {version[:60]}...")
        return True
    except Exception as e:
        print_error(f"Erreur: {e}")
        return False

def test_2_tables_exist():
    """Test 2: Vérification des tables"""
    print_test(2, "Vérification des tables")

    required_tables = [
        'supplier', 'customer', 'product',
        'purchase_order', 'purchase_order_item',
        'delivery_note', 'delivery_note_item',
        'supplier_invoice', 'invoice_item',
        'email_message', 'email_attachment'
    ]

    try:
        conn = get_db_connection()
        if not conn:
            print_error("Pas de connexion")
            return False

        cur = conn.cursor()
        all_ok = True

        for table in required_tables:
            cur.execute(f"""
                SELECT EXISTS (
                    SELECT FROM information_schema.tables
                    WHERE table_name = '{table}'
                );
            """)
            exists = cur.fetchone()[0]

            if exists:
                print_success(f"Table {table} existe")
            else:
                print_error(f"Table {table} manquante")
                all_ok = False

        cur.close()
        conn.close()
        return all_ok
    except Exception as e:
        print_error(f"Erreur: {e}")
        return False

def test_3_views_exist():
    """Test 3: Vérification des vues"""
    print_test(3, "Vérification des vues")

    required_views = [
        'v_order_delivery_gaps',
        'v_delivery_invoice_gaps',
        'v_invoice_payment_status',
        'v_order_summary'
    ]

    try:
        conn = get_db_connection()
        if not conn:
            print_error("Pas de connexion")
            return False

        cur = conn.cursor()
        all_ok = True

        for view in required_views:
            cur.execute(f"""
                SELECT EXISTS (
                    SELECT FROM information_schema.views
                    WHERE table_name = '{view}'
                );
            """)
            exists = cur.fetchone()[0]

            if exists:
                print_success(f"Vue {view} existe")
            else:
                print_error(f"Vue {view} manquante")
                all_ok = False

        cur.close()
        conn.close()
        return all_ok
    except Exception as e:
        print_error(f"Erreur: {e}")
        return False

def test_4_python_scripts():
    """Test 4: Scripts Python"""
    print_test(4, "Scripts Python")

    scripts = [
        'python_wrapper/run_bl_extraction.py',
        'python_wrapper/run_invoice_extraction.py'
    ]

    all_ok = True
    for script in scripts:
        if os.path.exists(script):
            print_success(f"Script {script} existe")
        else:
            print_error(f"Script {script} manquant")
            all_ok = False

    # Tester Python
    try:
        result = subprocess.run(
            ['python', '--version'],
            capture_output=True,
            text=True,
            timeout=5
        )
        if result.returncode == 0:
            version = result.stdout.strip()
            print_success(f"Python disponible: {version}")
        else:
            print_error("Python non accessible")
            all_ok = False
    except Exception as e:
        print_error(f"Python non trouvé: {e}")
        all_ok = False

    return all_ok

def test_5_python_packages():
    """Test 5: Packages Python"""
    print_test(5, "Packages Python")

    packages = ['psycopg2', 'pdfplumber', 'pytesseract', 'PIL']

    all_ok = True
    for package in packages:
        try:
            __import__(package)
            print_success(f"Package {package} installé")
        except ImportError:
            print_error(f"Package {package} manquant")
            print_warning(f"  Installez avec: pip install {package}")
            all_ok = False

    return all_ok

def test_6_tesseract():
    """Test 6: Tesseract OCR"""
    print_test(6, "Tesseract OCR")

    try:
        result = subprocess.run(
            ['tesseract', '--version'],
            capture_output=True,
            text=True,
            timeout=5
        )
        if result.returncode == 0:
            version = result.stdout.split('\n')[0]
            print_success(f"Tesseract installé: {version}")

            # Vérifier les langues
            result = subprocess.run(
                ['tesseract', '--list-langs'],
                capture_output=True,
                text=True,
                timeout=5
            )
            if 'fra' in result.stdout:
                print_success("Pack français disponible")
                return True
            else:
                print_warning("Pack français manquant")
                return True  # On ne bloque pas
        else:
            print_error("Tesseract non installé")
            return False
    except Exception as e:
        print_error(f"Tesseract non trouvé: {e}")
        return False

# ============================================
# TESTS D'INTÉGRATION
# ============================================

def test_7_insert_test_data():
    """Test 7: Insertion de données de test"""
    print_test(7, "Insertion de données de test")

    try:
        conn = get_db_connection()
        if not conn:
            print_error("Pas de connexion")
            return False

        cur = conn.cursor()

        # Insérer un fournisseur de test
        cur.execute("""
            INSERT INTO supplier (name, email, active)
            VALUES ('Test Supplier', 'test@test.com', true)
            ON CONFLICT DO NOTHING
            RETURNING supplier_id;
        """)

        result = cur.fetchone()
        if result:
            supplier_id = result[0]
            print_success(f"Fournisseur de test inséré (ID: {supplier_id})")
        else:
            print_success("Fournisseur de test déjà existant")

        # Insérer un produit de test
        cur.execute("""
            INSERT INTO product (reference, name, unit_of_measure, unit_price, active)
            VALUES ('TEST-001', 'Produit Test', 'UNIT', 99.99, true)
            ON CONFLICT DO NOTHING
            RETURNING product_id;
        """)

        result = cur.fetchone()
        if result:
            print_success(f"Produit de test inséré (ID: {result[0]})")
        else:
            print_success("Produit de test déjà existant")

        conn.commit()
        cur.close()
        conn.close()
        return True
    except Exception as e:
        print_error(f"Erreur: {e}")
        return False

def test_8_query_views():
    """Test 8: Requêtes sur les vues"""
    print_test(8, "Requêtes sur les vues")

    views = [
        'v_order_summary',
        'v_invoice_payment_status'
    ]

    try:
        conn = get_db_connection()
        if not conn:
            print_error("Pas de connexion")
            return False

        cur = conn.cursor()
        all_ok = True

        for view in views:
            try:
                cur.execute(f"SELECT COUNT(*) FROM {view};")
                count = cur.fetchone()[0]
                print_success(f"Vue {view}: {count} lignes")
            except Exception as e:
                print_error(f"Erreur sur {view}: {e}")
                all_ok = False

        cur.close()
        conn.close()
        return all_ok
    except Exception as e:
        print_error(f"Erreur: {e}")
        return False

# ============================================
# TESTS DE PERFORMANCE
# ============================================

def test_9_query_performance():
    """Test 9: Performance des requêtes"""
    print_test(9, "Performance des requêtes")

    queries = [
        ("SELECT COUNT(*) FROM email_message", "Comptage emails"),
        ("SELECT COUNT(*) FROM supplier", "Comptage fournisseurs"),
    ]

    try:
        conn = get_db_connection()
        if not conn:
            print_error("Pas de connexion")
            return False

        cur = conn.cursor()
        all_ok = True

        for query, description in queries:
            start = time.time()
            cur.execute(query)
            result = cur.fetchone()
            duration = time.time() - start

            if duration < 1.0:  # < 1 seconde
                print_success(f"{description}: {duration*1000:.2f}ms")
            else:
                print_warning(f"{description}: {duration:.2f}s (lent)")

        cur.close()
        conn.close()
        return all_ok
    except Exception as e:
        print_error(f"Erreur: {e}")
        return False

def test_10_database_size():
    """Test 10: Taille de la base"""
    print_test(10, "Taille de la base de données")

    try:
        conn = get_db_connection()
        if not conn:
            print_error("Pas de connexion")
            return False

        cur = conn.cursor()
        cur.execute("SELECT pg_size_pretty(pg_database_size('suivi_commande'));")
        size = cur.fetchone()[0]

        print_success(f"Taille de la base: {size}")

        cur.close()
        conn.close()
        return True
    except Exception as e:
        print_error(f"Erreur: {e}")
        return False

# ============================================
# FONCTION PRINCIPALE
# ============================================

def main():
    """Exécuter tous les tests"""
    print("=" * 70)
    print("TESTS END-TO-END - Système Suivi Commandes")
    print("=" * 70)
    print(f"Date: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}")
    print()

    # Liste des tests
    tests = [
        test_1_database_connection,
        test_2_tables_exist,
        test_3_views_exist,
        test_4_python_scripts,
        test_5_python_packages,
        test_6_tesseract,
        test_7_insert_test_data,
        test_8_query_views,
        test_9_query_performance,
        test_10_database_size
    ]

    # Exécuter les tests
    results = []
    for test in tests:
        try:
            result = test()
            results.append(result)
        except Exception as e:
            print_error(f"Exception non gérée: {e}")
            results.append(False)
        time.sleep(0.3)  # Pause entre les tests

    # Résumé
    print()
    print("=" * 70)
    print("RÉSUMÉ DES TESTS")
    print("=" * 70)

    passed = sum(results)
    total = len(results)
    percentage = (passed / total) * 100 if total > 0 else 0

    print(f"Tests exécutés : {total}")
    print(f"Tests réussis  : {passed}")
    print(f"Tests échoués  : {total - passed}")
    print(f"Taux de réussite: {percentage:.1f}%")
    print()

    if passed == total:
        print(f"{Colors.GREEN}✅ TOUS LES TESTS SONT PASSÉS !{Colors.END}")
        print()
        print("Le système est prêt à être utilisé.")
        print()
        print("Prochaines étapes:")
        print("1. Démarrer n8n: n8n")
        print("2. Ouvrir http://localhost:5678")
        print("3. Importer les workflows")
        print("4. Configurer Gmail OAuth2")
        print("5. Activer le workflow principal")
        print("=" * 70)
        return 0
    elif passed >= total * 0.7:  # 70% de réussite
        print(f"{Colors.YELLOW}⚠️  CERTAINS TESTS ONT ÉCHOUÉ{Colors.END}")
        print()
        print("Le système fonctionne partiellement.")
        print("Consultez les erreurs ci-dessus et corrigez les problèmes.")
        print("=" * 70)
        return 1
    else:
        print(f"{Colors.RED}❌ TROP DE TESTS ONT ÉCHOUÉ{Colors.END}")
        print()
        print("Le système n'est pas opérationnel.")
        print("Vérifiez l'installation et corrigez les erreurs.")
        print()
        print("Consultez:")
        print("- documentation/installation/INSTALL_*.md")
        print("- documentation/user_guide/TROUBLESHOOTING.md")
        print("=" * 70)
        return 2

if __name__ == "__main__":
    sys.exit(main())
