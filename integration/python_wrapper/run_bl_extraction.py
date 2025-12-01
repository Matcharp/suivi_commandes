#!/usr/bin/env python3
"""
Wrapper CLI pour extraction BL - Appelable depuis n8n
Usage: python run_bl_extraction.py <pdf_path> <supplier_id> [email_id] [attachment_id]

Ce script sert de pont entre n8n et les scripts d'extraction Python.
Il appelle le script d'extraction de bon de livraison et retourne un JSON
formaté pour n8n.
"""

import sys
import json
import os
from pathlib import Path

# Ajouter le chemin des scripts d'extraction
SCRIPT_DIR = Path(__file__).resolve().parent
PROJECT_ROOT = SCRIPT_DIR.parent.parent
PYTHON_SCRIPTS_PATH = PROJECT_ROOT / 'python_scripts' / 'src'
sys.path.insert(0, str(PYTHON_SCRIPTS_PATH))

try:
    from extract_delivery_note import extract_delivery_note
    from utils.db_connector import save_delivery_note, update_attachment_status
except ImportError as e:
    # Si les modules ne sont pas encore créés, on retourne une erreur explicite
    print(json.dumps({
        "success": False,
        "error": f"Module d'extraction non trouvé. Assurez-vous que la Partie 2 (scripts Python) est installée. Erreur: {str(e)}",
        "module_path": str(PYTHON_SCRIPTS_PATH)
    }))
    sys.exit(1)


def main():
    """Point d'entrée principal du wrapper."""

    # Validation des arguments
    if len(sys.argv) < 3:
        print(json.dumps({
            "success": False,
            "error": "Usage: python run_bl_extraction.py <pdf_path> <supplier_id> [email_id] [attachment_id]",
            "example": "python run_bl_extraction.py /path/to/bl.pdf 1 123 456"
        }))
        sys.exit(1)

    # Récupération des paramètres
    pdf_path = sys.argv[1]
    try:
        supplier_id = int(sys.argv[2])
    except ValueError:
        print(json.dumps({
            "success": False,
            "error": f"supplier_id doit être un entier, reçu: {sys.argv[2]}"
        }))
        sys.exit(1)

    email_id = int(sys.argv[3]) if len(sys.argv) > 3 and sys.argv[3] != 'null' else None
    attachment_id = int(sys.argv[4]) if len(sys.argv) > 4 and sys.argv[4] != 'null' else None

    # Vérification que le fichier PDF existe
    if not os.path.exists(pdf_path):
        print(json.dumps({
            "success": False,
            "error": f"Fichier PDF introuvable: {pdf_path}",
            "pdf_path": pdf_path
        }))
        sys.exit(1)

    try:
        # Extraction du PDF
        print(f"Extraction du BL depuis: {pdf_path}", file=sys.stderr)
        print(f"Fournisseur ID: {supplier_id}", file=sys.stderr)

        result = extract_delivery_note(pdf_path, supplier_id)

        # Seuil de confiance pour considérer l'extraction comme réussie
        CONFIDENCE_THRESHOLD = 0.80

        if result['success'] and result.get('confidence', 0) >= CONFIDENCE_THRESHOLD:
            # Sauvegarde en base de données
            try:
                delivery_id = save_delivery_note(result['data'], email_id)
                result['delivery_id'] = delivery_id
                result['database_saved'] = True

                print(f"✓ BL sauvegardé avec ID: {delivery_id}", file=sys.stderr)

                # Mise à jour statut attachment si fourni
                if attachment_id:
                    update_attachment_status(
                        attachment_id,
                        'PROCESSED',
                        result['data']
                    )
                    result['attachment_updated'] = True
                    print(f"✓ Attachment {attachment_id} mis à jour", file=sys.stderr)

            except Exception as db_error:
                result['database_saved'] = False
                result['database_error'] = str(db_error)
                print(f"✗ Erreur DB: {db_error}", file=sys.stderr)

                # On garde success=True car l'extraction a réussi
                # mais on signale l'erreur de sauvegarde
                result['warnings'] = result.get('warnings', [])
                result['warnings'].append(f"Extraction réussie mais erreur de sauvegarde: {str(db_error)}")
        else:
            # Échec de l'extraction
            result['database_saved'] = False
            print(f"✗ Extraction échouée (confiance: {result.get('confidence', 0):.2f})", file=sys.stderr)

            if attachment_id:
                try:
                    update_attachment_status(
                        attachment_id,
                        'ERROR',
                        {'errors': result.get('errors', []), 'confidence': result.get('confidence', 0)}
                    )
                    result['attachment_updated'] = True
                except Exception as e:
                    result['attachment_update_error'] = str(e)

        # Sortie JSON pour n8n (sur stdout)
        print(json.dumps(result, ensure_ascii=False, indent=2))

        # Code de sortie: 0 si succès, 1 si échec
        sys.exit(0 if result['success'] else 1)

    except Exception as e:
        # Erreur inattendue
        error_result = {
            "success": False,
            "error": f"Erreur inattendue: {str(e)}",
            "error_type": type(e).__name__,
            "pdf_path": pdf_path,
            "supplier_id": supplier_id,
            "email_id": email_id,
            "attachment_id": attachment_id
        }

        print(f"✗ ERREUR: {e}", file=sys.stderr)
        print(json.dumps(error_result, ensure_ascii=False, indent=2))
        sys.exit(1)


if __name__ == "__main__":
    main()
