"""
Script de monitoring du système
Vérifie l'état et détecte les problèmes

Usage: python documentation/maintenance/monitor.py
"""
import sys
import psycopg2
from datetime import datetime, timedelta

# Configuration
DB_CONFIG = {
    'host': 'localhost',
    'port': 8932,
    'database': 'suivi_commande',
    'user': 'postgres',
    'password': 'admin'
}

# Seuils d'alerte
THRESHOLDS = {
    'min_emails_per_day': 1,        # Minimum d'emails attendus par jour
    'max_failed_extractions': 5,    # Maximum d'extractions échouées tolérées
    'max_overdue_invoices': 10,     # Maximum de factures en retard tolérées
}

def get_db_connection():
    """Créer une connexion à la base"""
    try:
        return psycopg2.connect(**DB_CONFIG)
    except Exception as e:
        print(f"❌ ERREUR: Impossible de se connecter à PostgreSQL")
        print(f"   {e}")
        return None

def check_database_connection():
    """Vérifier la connexion à la base"""
    conn = get_db_connection()
    if conn:
        conn.close()
        return True, "✅ Connexion PostgreSQL OK"
    else:
        return False, "❌ Connexion PostgreSQL échouée"

def check_recent_emails():
    """Vérifier qu'on a reçu des emails récemment"""
    conn = get_db_connection()
    if not conn:
        return False, "❌ Impossible de vérifier les emails (pas de connexion)"

    try:
        cur = conn.cursor()
        cur.execute("""
            SELECT COUNT(*)
            FROM email_message
            WHERE received_at >= NOW() - INTERVAL '24 hours';
        """)
        count = cur.fetchone()[0]
        cur.close()
        conn.close()

        if count == 0:
            return False, f"⚠️  Aucun email reçu dans les dernières 24h (attendu: {THRESHOLDS['min_emails_per_day']})"
        elif count < THRESHOLDS['min_emails_per_day']:
            return False, f"⚠️  Seulement {count} email(s) reçu(s) aujourd'hui"
        else:
            return True, f"✅ {count} email(s) traité(s) aujourd'hui"
    except Exception as e:
        conn.close()
        return False, f"❌ Erreur lors de la vérification des emails: {e}"

def check_failed_extractions():
    """Vérifier les extractions échouées"""
    conn = get_db_connection()
    if not conn:
        return False, "❌ Impossible de vérifier les extractions (pas de connexion)"

    try:
        cur = conn.cursor()
        cur.execute("""
            SELECT COUNT(*)
            FROM email_attachment
            WHERE processing_status = 'ERROR'
            AND created_at >= NOW() - INTERVAL '24 hours';
        """)
        count = cur.fetchone()[0]
        cur.close()
        conn.close()

        if count > THRESHOLDS['max_failed_extractions']:
            return False, f"❌ {count} extraction(s) échouée(s) (seuil: {THRESHOLDS['max_failed_extractions']})"
        elif count > 0:
            return True, f"⚠️  {count} extraction(s) échouée(s)"
        else:
            return True, "✅ Aucune extraction échouée"
    except Exception as e:
        conn.close()
        return False, f"❌ Erreur lors de la vérification des extractions: {e}"

def check_overdue_invoices():
    """Vérifier les factures en retard"""
    conn = get_db_connection()
    if not conn:
        return False, "❌ Impossible de vérifier les factures (pas de connexion)"

    try:
        cur = conn.cursor()
        # Vérifier si la vue existe
        cur.execute("""
            SELECT EXISTS (
                SELECT FROM information_schema.views
                WHERE table_name = 'v_invoice_payment_status'
            );
        """)
        view_exists = cur.fetchone()[0]

        if not view_exists:
            cur.close()
            conn.close()
            return True, "⚠️  Vue v_invoice_payment_status non trouvée (base vide?)"

        cur.execute("""
            SELECT COUNT(*)
            FROM v_invoice_payment_status
            WHERE payment_category = 'OVERDUE';
        """)
        count = cur.fetchone()[0]
        cur.close()
        conn.close()

        if count > THRESHOLDS['max_overdue_invoices']:
            return False, f"❌ {count} facture(s) en retard (seuil: {THRESHOLDS['max_overdue_invoices']})"
        elif count > 0:
            return True, f"⚠️  {count} facture(s) en retard"
        else:
            return True, "✅ Aucune facture en retard"
    except Exception as e:
        conn.close()
        return False, f"❌ Erreur lors de la vérification des factures: {e}"

def check_database_size():
    """Vérifier la taille de la base"""
    conn = get_db_connection()
    if not conn:
        return True, "⚠️  Impossible de vérifier la taille de la base"

    try:
        cur = conn.cursor()
        cur.execute("""
            SELECT pg_size_pretty(pg_database_size('suivi_commande'));
        """)
        size = cur.fetchone()[0]
        cur.close()
        conn.close()

        return True, f"ℹ️  Taille de la base: {size}"
    except Exception as e:
        conn.close()
        return True, f"⚠️  Erreur lors de la vérification de la taille: {e}"

def get_statistics():
    """Obtenir des statistiques générales"""
    conn = get_db_connection()
    if not conn:
        return None

    try:
        cur = conn.cursor()
        cur.execute("""
            SELECT
                (SELECT COUNT(*) FROM email_message) as total_emails,
                (SELECT COUNT(*) FROM email_attachment) as total_attachments,
                (SELECT COUNT(*) FROM supplier) as total_suppliers,
                (SELECT COUNT(*) FROM purchase_order) as total_orders
        """)
        stats = cur.fetchone()
        cur.close()
        conn.close()

        return {
            'total_emails': stats[0],
            'total_attachments': stats[1],
            'total_suppliers': stats[2],
            'total_orders': stats[3]
        }
    except Exception as e:
        conn.close()
        return None

def main():
    """Fonction principale"""
    print("=" * 60)
    print("MONITORING - Système Suivi Commandes")
    print("=" * 60)
    print(f"Date: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}")
    print()

    # Checks
    checks = [
        ("Connexion Base", check_database_connection),
        ("Emails Récents", check_recent_emails),
        ("Extractions", check_failed_extractions),
        ("Factures en Retard", check_overdue_invoices),
        ("Taille Base", check_database_size)
    ]

    all_ok = True
    critical_error = False

    for name, check_func in checks:
        ok, message = check_func()
        print(f"{name:20} : {message}")

        if not ok:
            all_ok = False
            if "❌" in message:
                critical_error = True

    print()

    # Statistiques
    stats = get_statistics()
    if stats:
        print("=" * 60)
        print("STATISTIQUES")
        print("=" * 60)
        print(f"Emails totaux      : {stats['total_emails']:,}")
        print(f"Pièces jointes     : {stats['total_attachments']:,}")
        print(f"Fournisseurs       : {stats['total_suppliers']:,}")
        print(f"Commandes          : {stats['total_orders']:,}")
        print()

    # Résumé
    print("=" * 60)
    if all_ok and not critical_error:
        print("✅ Système opérationnel")
        print("=" * 60)
        return 0
    elif critical_error:
        print("❌ ATTENTION REQUISE - Erreurs critiques détectées")
        print("=" * 60)
        print()
        print("Actions recommandées:")
        print("1. Vérifier que PostgreSQL est démarré")
        print("2. Vérifier que n8n est actif")
        print("3. Consulter les logs dans logs/")
        print("4. Consulter documentation/user_guide/TROUBLESHOOTING.md")
        return 2
    else:
        print("⚠️  Attention requise - Avertissements détectés")
        print("=" * 60)
        return 1

if __name__ == "__main__":
    sys.exit(main())
