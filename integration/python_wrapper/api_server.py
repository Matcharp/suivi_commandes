#!/usr/bin/env python3
"""
API Flask pour extraction PDF - Alternative aux scripts CLI
Usage: python api_server.py

Cette API REST permet à n8n d'appeler les fonctions d'extraction via HTTP
plutôt que via des commandes CLI. Plus flexible mais nécessite un serveur actif.

Endpoints:
  POST /extract/delivery-note  - Extraire un bon de livraison
  POST /extract/invoice         - Extraire une facture
  GET  /health                  - Vérifier le statut de l'API
  GET  /                        - Documentation de l'API

Configuration via variables d'environnement:
  FLASK_PORT (default: 5000)
  FLASK_HOST (default: 0.0.0.0)
  FLASK_DEBUG (default: False)
"""

import sys
import os
from pathlib import Path
from flask import Flask, request, jsonify
from werkzeug.exceptions import BadRequest
import logging

# Configuration du logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)

# Ajouter le chemin des scripts d'extraction
SCRIPT_DIR = Path(__file__).resolve().parent
PROJECT_ROOT = SCRIPT_DIR.parent.parent
PYTHON_SCRIPTS_PATH = PROJECT_ROOT / 'python_scripts' / 'src'
sys.path.insert(0, str(PYTHON_SCRIPTS_PATH))

try:
    from extract_delivery_note import extract_delivery_note
    from extract_invoice import extract_invoice
    from utils.db_connector import (
        save_delivery_note,
        save_invoice,
        update_attachment_status
    )
    logger.info("✓ Modules d'extraction importés avec succès")
except ImportError as e:
    logger.error(f"✗ Erreur import modules: {e}")
    logger.error(f"Chemin recherché: {PYTHON_SCRIPTS_PATH}")
    logger.error("Assurez-vous que la Partie 2 (scripts Python) est installée")

# Création de l'application Flask
app = Flask(__name__)

# Configuration
app.config['JSON_AS_ASCII'] = False
app.config['MAX_CONTENT_LENGTH'] = 50 * 1024 * 1024  # 50 MB max


@app.route('/', methods=['GET'])
def index():
    """Documentation de l'API."""
    return jsonify({
        "api": "Suivi Commandes - Extraction API",
        "version": "1.0.0",
        "endpoints": {
            "POST /extract/delivery-note": "Extraire un bon de livraison",
            "POST /extract/invoice": "Extraire une facture",
            "GET /health": "Vérifier le statut de l'API"
        },
        "example_request": {
            "pdf_path": "/path/to/document.pdf",
            "supplier_id": 1,
            "email_id": 123,
            "attachment_id": 456
        }
    }), 200


@app.route('/health', methods=['GET'])
def health():
    """Endpoint de santé pour vérifier que l'API est active."""
    return jsonify({
        "status": "ok",
        "service": "extraction-api",
        "modules_loaded": True
    }), 200


@app.route('/extract/delivery-note', methods=['POST'])
def extract_bl():
    """
    Endpoint pour extraire un bon de livraison.

    Body JSON:
    {
        "pdf_path": "/path/to/bl.pdf",
        "supplier_id": 1,
        "email_id": 123,           # optionnel
        "attachment_id": 456        # optionnel
    }
    """
    try:
        data = request.get_json()
        if not data:
            raise BadRequest("Corps JSON requis")

        # Validation des paramètres requis
        pdf_path = data.get('pdf_path')
        supplier_id = data.get('supplier_id')

        if not pdf_path:
            raise BadRequest("pdf_path est requis")
        if supplier_id is None:
            raise BadRequest("supplier_id est requis")

        # Paramètres optionnels
        email_id = data.get('email_id')
        attachment_id = data.get('attachment_id')

        # Vérification que le fichier existe
        if not os.path.exists(pdf_path):
            return jsonify({
                "success": False,
                "error": f"Fichier PDF introuvable: {pdf_path}"
            }), 404

        logger.info(f"Extraction BL: {pdf_path} (supplier_id={supplier_id})")

        # Extraction
        result = extract_delivery_note(pdf_path, supplier_id)
        CONFIDENCE_THRESHOLD = 0.80

        if result['success'] and result.get('confidence', 0) >= CONFIDENCE_THRESHOLD:
            # Sauvegarde en base
            try:
                delivery_id = save_delivery_note(result['data'], email_id)
                result['delivery_id'] = delivery_id
                result['database_saved'] = True

                logger.info(f"✓ BL sauvegardé: ID={delivery_id}")

                # Mise à jour attachment
                if attachment_id:
                    update_attachment_status(attachment_id, 'PROCESSED', result['data'])
                    result['attachment_updated'] = True

            except Exception as db_error:
                logger.error(f"✗ Erreur DB: {db_error}")
                result['database_saved'] = False
                result['database_error'] = str(db_error)
                result['warnings'] = result.get('warnings', [])
                result['warnings'].append(f"Erreur sauvegarde: {str(db_error)}")
        else:
            # Échec extraction
            result['database_saved'] = False
            logger.warning(f"✗ Extraction BL échouée (confiance: {result.get('confidence', 0):.2f})")

            if attachment_id:
                try:
                    update_attachment_status(attachment_id, 'ERROR', {
                        'errors': result.get('errors', []),
                        'confidence': result.get('confidence', 0)
                    })
                except Exception as e:
                    logger.error(f"Erreur MAJ attachment: {e}")

        # Réponse
        status_code = 200 if result['success'] else 400
        return jsonify(result), status_code

    except BadRequest as e:
        return jsonify({"success": False, "error": str(e)}), 400
    except Exception as e:
        logger.exception("Erreur inattendue dans extract_bl")
        return jsonify({
            "success": False,
            "error": f"Erreur serveur: {str(e)}",
            "error_type": type(e).__name__
        }), 500


@app.route('/extract/invoice', methods=['POST'])
def extract_inv():
    """
    Endpoint pour extraire une facture.

    Body JSON:
    {
        "pdf_path": "/path/to/invoice.pdf",
        "supplier_id": 1,
        "email_id": 123,           # optionnel
        "attachment_id": 456        # optionnel
    }
    """
    try:
        data = request.get_json()
        if not data:
            raise BadRequest("Corps JSON requis")

        # Validation des paramètres requis
        pdf_path = data.get('pdf_path')
        supplier_id = data.get('supplier_id')

        if not pdf_path:
            raise BadRequest("pdf_path est requis")
        if supplier_id is None:
            raise BadRequest("supplier_id est requis")

        # Paramètres optionnels
        email_id = data.get('email_id')
        attachment_id = data.get('attachment_id')

        # Vérification que le fichier existe
        if not os.path.exists(pdf_path):
            return jsonify({
                "success": False,
                "error": f"Fichier PDF introuvable: {pdf_path}"
            }), 404

        logger.info(f"Extraction facture: {pdf_path} (supplier_id={supplier_id})")

        # Extraction
        result = extract_invoice(pdf_path, supplier_id)
        CONFIDENCE_THRESHOLD = 0.90  # Plus élevé pour les factures

        if result['success'] and result.get('confidence', 0) >= CONFIDENCE_THRESHOLD:
            # Sauvegarde en base
            try:
                invoice_id = save_invoice(result['data'], email_id)
                result['invoice_id'] = invoice_id
                result['database_saved'] = True

                logger.info(f"✓ Facture sauvegardée: ID={invoice_id}")

                # Mise à jour attachment
                if attachment_id:
                    update_attachment_status(attachment_id, 'PROCESSED', result['data'])
                    result['attachment_updated'] = True

            except Exception as db_error:
                logger.error(f"✗ Erreur DB: {db_error}")
                result['database_saved'] = False
                result['database_error'] = str(db_error)
                result['warnings'] = result.get('warnings', [])
                result['warnings'].append(f"Erreur sauvegarde: {str(db_error)}")
        else:
            # Échec extraction
            result['database_saved'] = False
            confidence = result.get('confidence', 0)
            logger.warning(f"✗ Extraction facture échouée (confiance: {confidence:.2f})")

            if attachment_id:
                try:
                    update_attachment_status(attachment_id, 'ERROR', {
                        'errors': result.get('errors', []),
                        'confidence': confidence,
                        'threshold': CONFIDENCE_THRESHOLD
                    })
                except Exception as e:
                    logger.error(f"Erreur MAJ attachment: {e}")

        # Validation totaux
        if result['success'] and 'data' in result and 'totals' in result['data']:
            totals = result['data']['totals']
            ht = totals.get('total_ht', 0)
            tva = totals.get('total_tva', 0)
            ttc = totals.get('total_ttc', 0)

            calculated_ttc = ht + tva
            diff = abs(calculated_ttc - ttc)

            if diff > 0.02:
                result['warnings'] = result.get('warnings', [])
                result['warnings'].append(
                    f"Incohérence totaux: HT({ht:.2f}) + TVA({tva:.2f}) != TTC({ttc:.2f}), écart: {diff:.2f}€"
                )
                logger.warning(f"⚠ Incohérence totaux: {diff:.2f}€")

        # Réponse
        status_code = 200 if result['success'] else 400
        return jsonify(result), status_code

    except BadRequest as e:
        return jsonify({"success": False, "error": str(e)}), 400
    except Exception as e:
        logger.exception("Erreur inattendue dans extract_inv")
        return jsonify({
            "success": False,
            "error": f"Erreur serveur: {str(e)}",
            "error_type": type(e).__name__
        }), 500


@app.errorhandler(404)
def not_found(e):
    return jsonify({"success": False, "error": "Endpoint non trouvé"}), 404


@app.errorhandler(500)
def internal_error(e):
    return jsonify({"success": False, "error": "Erreur serveur interne"}), 500


if __name__ == '__main__':
    # Configuration depuis variables d'environnement
    host = os.getenv('FLASK_HOST', '0.0.0.0')
    port = int(os.getenv('FLASK_PORT', 5000))
    debug = os.getenv('FLASK_DEBUG', 'False').lower() == 'true'

    logger.info(f"Démarrage API sur {host}:{port}")
    logger.info(f"Mode debug: {debug}")

    app.run(host=host, port=port, debug=debug)
