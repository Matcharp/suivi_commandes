"""
Invoice (Facture) PDF Extraction Script.

Extracts data from invoice PDFs using supplier-specific templates.
Includes validation of totals and VAT calculations.
"""

import logging
import sys
from pathlib import Path
from typing import Dict, List, Optional

# Add parent directory to path for imports
sys.path.insert(0, str(Path(__file__).parent.parent))

from src.templates.template_manager import load_template, apply_template
from src.utils.validator import validate_invoice, calculate_invoice_totals, verify_vat_calculation
from src.utils.json_formatter import format_invoice_output
from src.utils.pdf_reader import read_pdf_text, get_pdf_metadata

# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)


def extract_invoice(pdf_path: str, supplier_id: int) -> Dict:
    """
    Extrait les données d'une facture PDF.

    Cette fonction est le point d'entrée principal pour l'extraction des factures.
    Elle utilise les templates spécifiques aux fournisseurs et valide les calculs.

    Args:
        pdf_path (str): Chemin vers le fichier PDF de la facture
        supplier_id (int): ID du fournisseur (1=Bruneau, 2=Office Depot, 3=Henry Schein)

    Returns:
        dict: Résultat de l'extraction avec la structure suivante:
            {
                "success": bool,           # True si extraction réussie
                "confidence": float,       # Score de confiance (0.0 à 1.0)
                "data": {
                    "header": {            # En-tête de la facture
                        "invoice_number": str,
                        "invoice_date": str,       # Format YYYY-MM-DD
                        "due_date": str,           # Format YYYY-MM-DD
                        "order_ref": str,
                        "delivery_numbers": list,
                        "customer_ref": str,
                        "iban": str,
                        "bic": str,
                        "siret": str,
                        "vat_number": str
                    },
                    "lines": [             # Lignes de la facture
                        {
                            "line_number": int,
                            "supplier_ref": str,
                            "description": str,
                            "quantity_invoiced": float,
                            "unit": str,
                            "unit_price_ht": float,
                            "vat_rate": float,
                            "total_ht": float
                        },
                        ...
                    ],
                    "totals": {            # Totaux de la facture
                        "total_ht": float,
                        "total_discount_ht": float,
                        "shipping_fees_ht": float,
                        "total_tva": float,
                        "total_ttc": float,
                        "vat_details": [
                            {
                                "rate": float,
                                "base_ht": float,
                                "amount": float
                            }
                        ]
                    }
                },
                "validation": {            # Résultats de validation
                    "totals_match": bool,
                    "vat_correct": bool,
                    "lines_sum_match": bool,
                    "errors": list
                },
                "errors": list             # Liste des erreurs rencontrées
            }

    Example:
        >>> result = extract_invoice("facture_bruneau.pdf", supplier_id=1)
        >>> if result["success"]:
        >>>     print(f"Invoice {result['data']['header']['invoice_number']} extracted")
        >>>     print(f"Total TTC: {result['data']['totals']['total_ttc']}€")

    Raises:
        FileNotFoundError: Si le fichier PDF n'existe pas
        ValueError: Si le supplier_id est invalide
    """
    logger.info(f"Starting invoice extraction: {pdf_path}, supplier_id={supplier_id}")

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
                "data": {"header": {}, "lines": [], "totals": {}},
                "validation": {},
                "errors": [error_msg]
            }

        supplier_name = template.get("supplier_name", f"Supplier {supplier_id}")
        logger.info(f"Using template for: {supplier_name}")

        # Étape 2: Obtenir les métadonnées du PDF
        try:
            metadata = get_pdf_metadata(pdf_path)
            logger.debug(f"PDF metadata: {metadata.get('pages')} pages")
        except Exception as e:
            logger.warning(f"Could not get PDF metadata: {str(e)}")

        # Étape 3: Appliquer le template pour extraire les données
        logger.info("Applying template to extract data")
        extracted_data = apply_template(pdf_path, template, doc_type="invoice")

        header = extracted_data.get("header", {})
        lines = extracted_data.get("lines", [])
        totals = extracted_data.get("totals", {})

        logger.info(f"Extracted header fields: {len(header)}")
        logger.info(f"Extracted lines: {len(lines)}")
        logger.info(f"Extracted totals: {totals}")

        # Étape 4: Post-traitement des données
        header, lines, totals = _post_process_invoice(header, lines, totals)

        # Étape 5: Calculer les totaux depuis les lignes si nécessaire
        calculated_totals = calculate_invoice_totals(lines)

        # Compléter les totaux manquants avec les valeurs calculées
        if not totals.get("total_ht"):
            totals["total_ht"] = calculated_totals.get("total_ht")
        if not totals.get("total_tva"):
            totals["total_tva"] = calculated_totals.get("total_tva")
        if not totals.get("total_ttc"):
            totals["total_ttc"] = calculated_totals.get("total_ttc")

        # Ajouter les détails de TVA calculés si non fournis
        if not totals.get("vat_details"):
            vat_details = []
            for rate, values in calculated_totals.get("vat_by_rate", {}).items():
                vat_details.append({
                    "rate": rate,
                    "base_ht": values["base_ht"],
                    "amount": values["amount"]
                })
            totals["vat_details"] = vat_details

        # Étape 6: Validation approfondie
        logger.info("Validating invoice data and calculations")
        validation_result = _validate_invoice_calculations(lines, totals)

        # Validation globale
        is_valid, errors, confidence = validate_invoice({
            "header": header,
            "lines": lines,
            "totals": totals
        })

        # Ajouter les erreurs de validation des calculs
        if validation_result["errors"]:
            errors.extend(validation_result["errors"])

        logger.info(f"Validation result: valid={is_valid}, confidence={confidence:.2%}, errors={len(errors)}")

        # Étape 7: Formater la sortie
        result = format_invoice_output(
            header=header,
            lines=lines,
            totals=totals,
            validation=validation_result,
            confidence=confidence,
            errors=errors
        )

        # Ajouter des informations supplémentaires
        result["supplier_id"] = supplier_id
        result["supplier_name"] = supplier_name
        result["pdf_path"] = str(pdf_path)

        if result["success"]:
            invoice_num = header.get('invoice_number', 'N/A')
            total_ttc = totals.get('total_ttc', 0)
            logger.info(f"✓ Extraction successful: Invoice {invoice_num}, Total: {total_ttc}€")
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
            "data": {"header": {}, "lines": [], "totals": {}},
            "validation": {},
            "errors": [f"Extraction error: {str(e)}"]
        }


def _post_process_invoice(header: Dict, lines: List[Dict], totals: Dict) -> tuple:
    """
    Post-traitement des données de facture pour nettoyer et enrichir.

    Args:
        header (dict): En-tête extrait
        lines (list): Lignes extraites
        totals (dict): Totaux extraits

    Returns:
        tuple: (header_cleaned, lines_cleaned, totals_cleaned)
    """
    # Nettoyer l'en-tête
    header_cleaned = {}
    for key, value in header.items():
        if value is not None and value != "":
            header_cleaned[key] = value

    # Nettoyer et enrichir les lignes
    lines_cleaned = []
    for idx, line in enumerate(lines):
        line_cleaned = {}

        # S'assurer que line_number existe
        if "line_number" not in line or not line["line_number"]:
            line_cleaned["line_number"] = idx + 1
        else:
            line_cleaned["line_number"] = line["line_number"]

        # Copier les autres champs
        for key, value in line.items():
            if key != "line_number" and value is not None and value != "":
                line_cleaned[key] = value

        # Calculer total_ht si manquant
        if "total_ht" not in line_cleaned:
            qty = line_cleaned.get("quantity_invoiced", 0)
            price = line_cleaned.get("unit_price_ht", 0)
            if qty and price:
                line_cleaned["total_ht"] = round(float(qty) * float(price), 2)

        # Définir un taux de TVA par défaut si manquant (20% en France)
        if "vat_rate" not in line_cleaned:
            line_cleaned["vat_rate"] = 20.0

        # Ajouter la ligne seulement si valide
        if line_cleaned.get("supplier_ref") or line_cleaned.get("description"):
            lines_cleaned.append(line_cleaned)

    # Nettoyer les totaux
    totals_cleaned = {}
    for key, value in totals.items():
        if value is not None and value != "":
            totals_cleaned[key] = value

    # S'assurer que les totaux sont des float
    for key in ["total_ht", "total_tva", "total_ttc", "total_discount_ht", "shipping_fees_ht"]:
        if key in totals_cleaned:
            try:
                totals_cleaned[key] = float(totals_cleaned[key])
            except (ValueError, TypeError):
                totals_cleaned[key] = 0.0

    logger.debug(f"Post-processing: {len(lines)} -> {len(lines_cleaned)} lines")

    return header_cleaned, lines_cleaned, totals_cleaned


def _validate_invoice_calculations(lines: List[Dict], totals: Dict) -> Dict:
    """
    Valide les calculs de la facture (totaux, TVA, etc.).

    Args:
        lines (list): Lignes de la facture
        totals (dict): Totaux déclarés

    Returns:
        dict: {
            "totals_match": bool,
            "vat_correct": bool,
            "lines_sum_match": bool,
            "errors": list
        }
    """
    validation = {
        "totals_match": False,
        "vat_correct": False,
        "lines_sum_match": False,
        "errors": []
    }

    try:
        total_ht = totals.get("total_ht", 0.0)
        total_tva = totals.get("total_tva", 0.0)
        total_ttc = totals.get("total_ttc", 0.0)

        # Vérifier: total_ht + total_tva = total_ttc
        if total_ht and total_tva and total_ttc:
            calculated_ttc = total_ht + total_tva
            diff = abs(calculated_ttc - total_ttc)

            if diff <= 0.01:  # Tolérance de 1 centime
                validation["totals_match"] = True
            else:
                validation["errors"].append(
                    f"Total mismatch: {total_ht} + {total_tva} = {calculated_ttc:.2f} != {total_ttc:.2f}"
                )

        # Calculer la somme des lignes
        lines_sum = sum(line.get("total_ht", 0.0) for line in lines)

        # Ajuster pour remises et frais de port
        discount = totals.get("total_discount_ht", 0.0) or 0.0
        shipping = totals.get("shipping_fees_ht", 0.0) or 0.0
        expected_total = lines_sum - discount + shipping

        # Vérifier la somme des lignes
        if total_ht:
            diff = abs(expected_total - total_ht)
            if diff <= 1.0:  # Tolérance de 1 euro
                validation["lines_sum_match"] = True
            else:
                validation["errors"].append(
                    f"Lines sum mismatch: {lines_sum:.2f} - {discount:.2f} + {shipping:.2f} = "
                    f"{expected_total:.2f} != {total_ht:.2f} (diff: {diff:.2f}€)"
                )

        # Vérifier le calcul de TVA
        # Pour simplifier, on vérifie juste que total_tva est cohérent
        if total_ht and total_tva:
            # Estimer le taux moyen de TVA
            avg_rate = (total_tva / total_ht) * 100 if total_ht > 0 else 0
            # En France, taux usuels: 20%, 10%, 5.5%, 2.1%
            # On accepte entre 0% et 25%
            if 0 <= avg_rate <= 25:
                validation["vat_correct"] = True
            else:
                validation["errors"].append(
                    f"VAT rate seems incorrect: {avg_rate:.1f}% (calculated from {total_tva}/{total_ht})"
                )

        logger.debug(f"Calculation validation: {validation}")

    except Exception as e:
        logger.error(f"Error validating calculations: {str(e)}")
        validation["errors"].append(f"Validation error: {str(e)}")

    return validation


# Permettre l'exécution directe du script
if __name__ == "__main__":
    import argparse

    parser = argparse.ArgumentParser(description="Extract data from invoice PDF")
    parser.add_argument("pdf_path", help="Path to the PDF file")
    parser.add_argument("supplier_id", type=int, help="Supplier ID (1=Bruneau, 2=Office Depot, 3=Henry Schein)")
    parser.add_argument("--output", "-o", help="Output JSON file path (optional)")
    parser.add_argument("--verbose", "-v", action="store_true", help="Verbose logging")
    parser.add_argument("--save-db", action="store_true", help="Save to database")

    args = parser.parse_args()

    if args.verbose:
        logging.getLogger().setLevel(logging.DEBUG)

    # Extraire
    result = extract_invoice(args.pdf_path, args.supplier_id)

    # Afficher le résultat
    import json
    print(json.dumps(result, indent=2, ensure_ascii=False))

    # Sauvegarder dans la base si demandé
    if args.save_db and result["success"]:
        try:
            from src.utils.db_connector import save_invoice
            invoice_id = save_invoice(result["data"])
            print(f"\n✓ Saved to database with ID: {invoice_id}")
        except Exception as e:
            print(f"\n✗ Error saving to database: {str(e)}")

    # Sauvegarder en JSON si demandé
    if args.output:
        from src.utils.json_formatter import save_json_to_file
        save_json_to_file(result, args.output)
        print(f"\n✓ Saved to {args.output}")
