"""
Delivery Note (Bon de Livraison) PDF Extraction Script.

Extracts data from delivery note PDFs using supplier-specific templates.
"""

import logging
import sys
from pathlib import Path
from typing import Dict, Optional

# Add parent directory to path for imports
sys.path.insert(0, str(Path(__file__).parent.parent))

from src.templates.template_manager import load_template, apply_template
from src.utils.validator import validate_delivery_note
from src.utils.json_formatter import format_delivery_note_output
from src.utils.pdf_reader import read_pdf_text, get_pdf_metadata

# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)


def extract_delivery_note(pdf_path: str, supplier_id: int) -> Dict:
    """
    Extrait les données d'un bon de livraison PDF.

    Cette fonction est le point d'entrée principal pour l'extraction des BL.
    Elle utilise les templates spécifiques aux fournisseurs pour extraire
    les données de manière structurée.

    Args:
        pdf_path (str): Chemin vers le fichier PDF du bon de livraison
        supplier_id (int): ID du fournisseur (1=Bruneau, 2=Office Depot, 3=Henry Schein)

    Returns:
        dict: Résultat de l'extraction avec la structure suivante:
            {
                "success": bool,           # True si extraction réussie
                "confidence": float,       # Score de confiance (0.0 à 1.0)
                "data": {
                    "header": {            # En-tête du BL
                        "delivery_number": str,
                        "delivery_date": str,      # Format YYYY-MM-DD
                        "order_ref": str,
                        "carrier_name": str,
                        "tour_number": str,
                        "weight_kg": float,
                        "volume_dm3": float,
                        "nb_colis": int
                    },
                    "lines": [             # Lignes du BL
                        {
                            "line_number": int,
                            "supplier_ref": str,
                            "description": str,
                            "quantity_delivered": float,
                            "unit": str,
                            "colis_info": str
                        },
                        ...
                    ]
                },
                "errors": list             # Liste des erreurs rencontrées
            }

    Example:
        >>> result = extract_delivery_note("bl_bruneau.pdf", supplier_id=1)
        >>> if result["success"]:
        >>>     print(f"BL {result['data']['header']['delivery_number']} extracted")
        >>>     print(f"Confidence: {result['confidence']:.2%}")

    Raises:
        FileNotFoundError: Si le fichier PDF n'existe pas
        ValueError: Si le supplier_id est invalide
    """
    logger.info(f"Starting delivery note extraction: {pdf_path}, supplier_id={supplier_id}")

    try:
        # Validation des paramètres
        pdf_file = Path(pdf_path)
        if not pdf_file.exists():
            logger.error(f"PDF file not found: {pdf_path}")
            raise FileNotFoundError(f"PDF file not found: {pdf_path}")

        if not isinstance(supplier_id, int) or supplier_id < 1:
            logger.error(f"Invalid supplier_id: {supplier_id}")
            raise ValueError(f"Invalid supplier_id: {supplier_id}")

        # Étape 1: Charger le template du fournisseur
        logger.info(f"Loading template for supplier {supplier_id}")
        template = load_template(supplier_id)

        if not template:
            error_msg = f"No template found for supplier_id {supplier_id}"
            logger.error(error_msg)
            return {
                "success": False,
                "confidence": 0.0,
                "data": {"header": {}, "lines": []},
                "errors": [error_msg]
            }

        supplier_name = template.get("supplier_name", f"Supplier {supplier_id}")
        logger.info(f"Using template for: {supplier_name}")

        # Étape 2: Obtenir les métadonnées du PDF (pour info)
        try:
            metadata = get_pdf_metadata(pdf_path)
            logger.debug(f"PDF metadata: {metadata.get('pages')} pages")
        except Exception as e:
            logger.warning(f"Could not get PDF metadata: {str(e)}")

        # Étape 3: Appliquer le template pour extraire les données
        logger.info("Applying template to extract data")
        extracted_data = apply_template(pdf_path, template, doc_type="delivery_note")

        header = extracted_data.get("header", {})
        lines = extracted_data.get("lines", [])

        logger.info(f"Extracted header fields: {len(header)}")
        logger.info(f"Extracted lines: {len(lines)}")

        # Étape 4: Post-traitement des données
        header, lines = _post_process_delivery_note(header, lines)

        # Étape 5: Validation des données
        logger.info("Validating extracted data")
        is_valid, errors, confidence = validate_delivery_note({
            "header": header,
            "lines": lines
        })

        logger.info(f"Validation result: valid={is_valid}, confidence={confidence:.2%}, errors={len(errors)}")

        # Étape 6: Formater la sortie
        result = format_delivery_note_output(
            header=header,
            lines=lines,
            confidence=confidence,
            errors=errors
        )

        # Ajouter des informations supplémentaires
        result["supplier_id"] = supplier_id
        result["supplier_name"] = supplier_name
        result["pdf_path"] = str(pdf_path)

        if result["success"]:
            logger.info(f"✓ Extraction successful: BL {header.get('delivery_number')}")
        else:
            logger.warning(f"✗ Extraction completed with errors (confidence={confidence:.2%})")

        return result

    except FileNotFoundError:
        raise
    except ValueError:
        raise
    except Exception as e:
        logger.error(f"Unexpected error during extraction: {str(e)}", exc_info=True)
        return {
            "success": False,
            "confidence": 0.0,
            "data": {"header": {}, "lines": []},
            "errors": [f"Extraction error: {str(e)}"]
        }


def _post_process_delivery_note(header: Dict, lines: List[Dict]) -> tuple:
    """
    Post-traitement des données extraites pour nettoyer et enrichir.

    Args:
        header (dict): En-tête extrait
        lines (list): Lignes extraites

    Returns:
        tuple: (header_cleaned, lines_cleaned)
    """
    # Nettoyer l'en-tête
    header_cleaned = {}
    for key, value in header.items():
        if value is not None and value != "":
            header_cleaned[key] = value

    # Nettoyer et numéroter les lignes
    lines_cleaned = []
    for idx, line in enumerate(lines):
        line_cleaned = {}

        # S'assurer que line_number existe
        if "line_number" not in line or not line["line_number"]:
            line_cleaned["line_number"] = idx + 1
        else:
            line_cleaned["line_number"] = line["line_number"]

        # Copier les autres champs non vides
        for key, value in line.items():
            if key != "line_number" and value is not None and value != "":
                line_cleaned[key] = value

        # Ajouter la ligne seulement si elle a au moins supplier_ref ou description
        if line_cleaned.get("supplier_ref") or line_cleaned.get("description"):
            lines_cleaned.append(line_cleaned)

    logger.debug(f"Post-processing: {len(lines)} -> {len(lines_cleaned)} lines")

    return header_cleaned, lines_cleaned


def extract_delivery_note_fallback(pdf_path: str, supplier_id: int) -> Dict:
    """
    Méthode de fallback pour extraire un BL sans template (extraction générique).

    Utilisée quand le template échoue ou n'est pas disponible.
    Utilise des patterns génériques et de la détection automatique.

    Args:
        pdf_path (str): Chemin vers le PDF
        supplier_id (int): ID du fournisseur

    Returns:
        dict: Résultat de l'extraction (même format que extract_delivery_note)
    """
    logger.warning("Using fallback extraction method (generic patterns)")

    try:
        # Lire tout le texte du PDF
        text = read_pdf_text(pdf_path)

        # Patterns génériques
        import re

        header = {}

        # Chercher le numéro de BL
        patterns_bl = [
            r"(?:BL|Bon de livraison|Delivery Note|Packing Slip)\\s*(?:n°|#|No)?\\s*:?\\s*([A-Z0-9-]+)",
            r"Livraison\\s*(?:n°|#)?\\s*:?\\s*([A-Z0-9-]+)"
        ]
        for pattern in patterns_bl:
            match = re.search(pattern, text, re.IGNORECASE)
            if match:
                header["delivery_number"] = match.group(1).strip()
                break

        # Chercher la date
        date_match = re.search(r"(\d{2}[/-]\d{2}[/-]\d{4})", text)
        if date_match:
            date_str = date_match.group(1)
            # Convertir au format YYYY-MM-DD
            parts = re.split(r'[/-]', date_str)
            if len(parts) == 3:
                header["delivery_date"] = f"{parts[2]}-{parts[1]}-{parts[0]}"

        # Chercher la commande
        order_match = re.search(r"(?:Commande|Order|PO)\\s*(?:n°|#)?\\s*:?\\s*([A-Z0-9-]+)", text, re.IGNORECASE)
        if order_match:
            header["order_ref"] = order_match.group(1).strip()

        # Pour les lignes, utiliser la détection automatique de tables
        from src.utils.pdf_reader import detect_tables

        lines = []
        tables = detect_tables(pdf_path, page=0)

        if tables:
            # Prendre la plus grande table
            largest_table = max(tables, key=lambda t: t["rows"] * t["cols"])
            table_data = largest_table["data"]

            # Essayer de deviner la structure
            for row_idx, row in enumerate(table_data):
                if row_idx == 0:  # Skip header
                    continue

                if len(row) >= 3:  # Au moins 3 colonnes
                    line = {
                        "line_number": row_idx,
                        "supplier_ref": row[0] if len(row) > 0 else "",
                        "description": row[1] if len(row) > 1 else "",
                        "quantity_delivered": row[-1] if len(row) > 2 else ""  # Dernière colonne souvent qty
                    }

                    # Nettoyer
                    try:
                        line["quantity_delivered"] = float(re.sub(r'[^\d.]', '', line["quantity_delivered"]))
                    except:
                        pass

                    if line.get("supplier_ref") or line.get("description"):
                        lines.append(line)

        # Valider
        is_valid, errors, confidence = validate_delivery_note({
            "header": header,
            "lines": lines
        })

        result = format_delivery_note_output(
            header=header,
            lines=lines,
            confidence=confidence,
            errors=errors
        )

        result["fallback_used"] = True
        logger.info(f"Fallback extraction: {len(lines)} lines, confidence={confidence:.2%}")

        return result

    except Exception as e:
        logger.error(f"Fallback extraction failed: {str(e)}")
        return {
            "success": False,
            "confidence": 0.0,
            "data": {"header": {}, "lines": []},
            "errors": [f"Fallback extraction error: {str(e)}"],
            "fallback_used": True
        }


# Permettre l'exécution directe du script
if __name__ == "__main__":
    import argparse

    parser = argparse.ArgumentParser(description="Extract data from delivery note PDF")
    parser.add_argument("pdf_path", help="Path to the PDF file")
    parser.add_argument("supplier_id", type=int, help="Supplier ID (1=Bruneau, 2=Office Depot, 3=Henry Schein)")
    parser.add_argument("--output", "-o", help="Output JSON file path (optional)")
    parser.add_argument("--verbose", "-v", action="store_true", help="Verbose logging")

    args = parser.parse_args()

    if args.verbose:
        logging.getLogger().setLevel(logging.DEBUG)

    # Extraire
    result = extract_delivery_note(args.pdf_path, args.supplier_id)

    # Afficher le résultat
    import json
    print(json.dumps(result, indent=2, ensure_ascii=False))

    # Sauvegarder si demandé
    if args.output:
        from src.utils.json_formatter import save_json_to_file
        save_json_to_file(result, args.output)
        print(f"\n✓ Saved to {args.output}")
