"""
Data validation utilities for delivery notes and invoices.
Validates extracted data and calculates confidence scores.
"""

import logging
import re
from datetime import datetime
from typing import Dict, List, Tuple

logger = logging.getLogger(__name__)

# Tolerance for VAT calculations (in euros)
VAT_TOLERANCE = 0.01


def validate_delivery_note(data: Dict) -> Tuple[bool, List[str], float]:
    """
    Valide les données d'un bon de livraison.

    Args:
        data (dict): Données extraites du BL avec structure:
                     {"header": {...}, "lines": [...]}

    Returns:
        tuple: (is_valid: bool, errors: list, confidence: float)
               - is_valid: True si validation OK
               - errors: Liste des erreurs détectées
               - confidence: Score de confiance (0.0 à 1.0)

    Example:
        >>> is_valid, errors, confidence = validate_delivery_note(bl_data)
        >>> if is_valid:
        >>>     print(f"Valid BL with {confidence:.2%} confidence")
    """
    errors = []
    required_fields = 0
    found_fields = 0

    try:
        header = data.get("header", {})
        lines = data.get("lines", [])

        # Validation header - Delivery number (OBLIGATOIRE)
        required_fields += 1
        delivery_number = header.get("delivery_number", "").strip()
        if delivery_number:
            found_fields += 1
        else:
            errors.append("Missing required field: delivery_number")

        # Validation header - Delivery date (OBLIGATOIRE)
        required_fields += 1
        delivery_date = header.get("delivery_date", "").strip()
        if delivery_date:
            if _validate_date(delivery_date):
                found_fields += 1
            else:
                errors.append(f"Invalid delivery_date format: {delivery_date} (expected YYYY-MM-DD)")
        else:
            errors.append("Missing required field: delivery_date")

        # Validation lines - Au moins 1 ligne
        required_fields += 1
        if lines and len(lines) > 0:
            found_fields += 1
        else:
            errors.append("No lines found in delivery note")

        # Validation de chaque ligne
        for idx, line in enumerate(lines):
            line_num = idx + 1

            # supplier_ref obligatoire
            required_fields += 1
            supplier_ref = line.get("supplier_ref", "").strip()
            if supplier_ref:
                found_fields += 1
            else:
                errors.append(f"Line {line_num}: Missing supplier_ref")

            # description obligatoire
            required_fields += 1
            description = line.get("description", "").strip()
            if description:
                found_fields += 1
            else:
                errors.append(f"Line {line_num}: Missing description")

            # quantity_delivered obligatoire et > 0
            required_fields += 1
            quantity = line.get("quantity_delivered")
            if quantity is not None:
                try:
                    qty = float(quantity)
                    if qty > 0:
                        found_fields += 1
                    else:
                        errors.append(f"Line {line_num}: quantity_delivered must be > 0")
                except (ValueError, TypeError):
                    errors.append(f"Line {line_num}: Invalid quantity_delivered: {quantity}")
            else:
                errors.append(f"Line {line_num}: Missing quantity_delivered")

        # Calcul du score de confiance
        confidence = found_fields / required_fields if required_fields > 0 else 0.0

        # Validation OK si confidence > 0.80 (80%)
        is_valid = confidence >= 0.80 and len(errors) == 0

        logger.info(f"BL validation: valid={is_valid}, confidence={confidence:.2%}, errors={len(errors)}")

        return is_valid, errors, confidence

    except Exception as e:
        logger.error(f"Error validating delivery note: {str(e)}")
        return False, [f"Validation error: {str(e)}"], 0.0


def validate_invoice(data: Dict) -> Tuple[bool, List[str], float]:
    """
    Valide les données d'une facture avec vérification des totaux.

    Args:
        data (dict): Données extraites de la facture avec structure:
                     {"header": {...}, "lines": [...], "totals": {...}}

    Returns:
        tuple: (is_valid: bool, errors: list, confidence: float)

    Example:
        >>> is_valid, errors, confidence = validate_invoice(invoice_data)
    """
    errors = []
    required_fields = 0
    found_fields = 0

    try:
        header = data.get("header", {})
        lines = data.get("lines", [])
        totals = data.get("totals", {})

        # === VALIDATION HEADER ===

        # Invoice number (OBLIGATOIRE)
        required_fields += 1
        invoice_number = header.get("invoice_number", "").strip()
        if invoice_number:
            found_fields += 1
        else:
            errors.append("Missing required field: invoice_number")

        # Invoice date (OBLIGATOIRE)
        required_fields += 1
        invoice_date = header.get("invoice_date", "").strip()
        if invoice_date:
            if _validate_date(invoice_date):
                found_fields += 1
            else:
                errors.append(f"Invalid invoice_date format: {invoice_date}")
        else:
            errors.append("Missing required field: invoice_date")

        # Due date (OBLIGATOIRE)
        required_fields += 1
        due_date = header.get("due_date", "").strip()
        if due_date:
            if _validate_date(due_date):
                found_fields += 1
            else:
                errors.append(f"Invalid due_date format: {due_date}")
        else:
            errors.append("Missing required field: due_date")

        # === VALIDATION LINES ===

        # Au moins 1 ligne
        required_fields += 1
        if lines and len(lines) > 0:
            found_fields += 1
        else:
            errors.append("No lines found in invoice")

        # Validation de chaque ligne
        lines_total_ht = 0.0
        for idx, line in enumerate(lines):
            line_num = idx + 1

            # supplier_ref obligatoire
            required_fields += 1
            if line.get("supplier_ref", "").strip():
                found_fields += 1
            else:
                errors.append(f"Line {line_num}: Missing supplier_ref")

            # description obligatoire
            required_fields += 1
            if line.get("description", "").strip():
                found_fields += 1
            else:
                errors.append(f"Line {line_num}: Missing description")

            # quantity_invoiced obligatoire
            required_fields += 1
            quantity = line.get("quantity_invoiced")
            if quantity is not None and _is_valid_number(quantity):
                found_fields += 1
            else:
                errors.append(f"Line {line_num}: Invalid quantity_invoiced")

            # unit_price_ht obligatoire
            required_fields += 1
            unit_price = line.get("unit_price_ht")
            if unit_price is not None and _is_valid_number(unit_price):
                found_fields += 1

                # Calculer le total ligne si possible
                try:
                    qty = float(quantity) if quantity else 0
                    price = float(unit_price)
                    line_total = qty * price

                    # Vérifier avec le total_ht de la ligne si fourni
                    stated_total = line.get("total_ht")
                    if stated_total is not None:
                        diff = abs(line_total - float(stated_total))
                        if diff > VAT_TOLERANCE:
                            errors.append(
                                f"Line {line_num}: total_ht mismatch "
                                f"(calculated: {line_total:.2f}, stated: {stated_total})"
                            )

                    lines_total_ht += line_total

                except (ValueError, TypeError) as e:
                    errors.append(f"Line {line_num}: Error calculating total: {str(e)}")
            else:
                errors.append(f"Line {line_num}: Invalid unit_price_ht")

        # === VALIDATION TOTALS ===

        # total_ht (OBLIGATOIRE)
        required_fields += 1
        total_ht = totals.get("total_ht")
        if total_ht is not None and _is_valid_number(total_ht):
            found_fields += 1
            total_ht = float(total_ht)
        else:
            errors.append("Missing or invalid total_ht")
            total_ht = 0.0

        # total_tva (OBLIGATOIRE)
        required_fields += 1
        total_tva = totals.get("total_tva")
        if total_tva is not None and _is_valid_number(total_tva):
            found_fields += 1
            total_tva = float(total_tva)
        else:
            errors.append("Missing or invalid total_tva")
            total_tva = 0.0

        # total_ttc (OBLIGATOIRE)
        required_fields += 1
        total_ttc = totals.get("total_ttc")
        if total_ttc is not None and _is_valid_number(total_ttc):
            found_fields += 1
            total_ttc = float(total_ttc)
        else:
            errors.append("Missing or invalid total_ttc")
            total_ttc = 0.0

        # === VERIFICATION COHERENCE ===

        # Vérifier total_ht + total_tva = total_ttc
        if total_ht and total_tva and total_ttc:
            calculated_ttc = total_ht + total_tva
            diff = abs(calculated_ttc - total_ttc)
            if diff > VAT_TOLERANCE:
                errors.append(
                    f"Totals mismatch: total_ht ({total_ht:.2f}) + total_tva ({total_tva:.2f}) "
                    f"!= total_ttc ({total_ttc:.2f}), diff: {diff:.2f}"
                )

        # Vérifier somme des lignes = total_ht (avec tolérance pour remises/frais)
        if lines_total_ht > 0 and total_ht > 0:
            # Ajuster pour les remises et frais de port si fournis
            discount = totals.get("total_discount_ht", 0.0) or 0.0
            shipping = totals.get("shipping_fees_ht", 0.0) or 0.0

            expected_total = lines_total_ht - float(discount) + float(shipping)
            diff = abs(expected_total - total_ht)

            # Tolérance plus large pour la somme des lignes (peut y avoir des arrondis)
            if diff > 1.0:  # 1 euro de tolérance
                errors.append(
                    f"Lines sum mismatch: sum_lines ({lines_total_ht:.2f}) "
                    f"- discount ({discount:.2f}) + shipping ({shipping:.2f}) "
                    f"= {expected_total:.2f} != total_ht ({total_ht:.2f})"
                )

        # Calcul du score de confiance
        confidence = found_fields / required_fields if required_fields > 0 else 0.0

        # Validation OK si confidence > 0.90 (90%) et pas d'erreurs critiques
        is_valid = confidence >= 0.90 and len(errors) == 0

        logger.info(f"Invoice validation: valid={is_valid}, confidence={confidence:.2%}, errors={len(errors)}")

        return is_valid, errors, confidence

    except Exception as e:
        logger.error(f"Error validating invoice: {str(e)}")
        return False, [f"Validation error: {str(e)}"], 0.0


def calculate_invoice_totals(lines: List[Dict]) -> Dict[str, float]:
    """
    Calcule les totaux d'une facture à partir des lignes.

    Args:
        lines (list): Liste des lignes de facture

    Returns:
        dict: {
            "total_ht": float,
            "total_tva": float,
            "total_ttc": float,
            "vat_by_rate": {rate: {base_ht, amount}, ...}
        }
    """
    try:
        total_ht = 0.0
        vat_by_rate = {}

        for line in lines:
            # Calculer le total HT de la ligne
            quantity = float(line.get("quantity_invoiced", 0))
            unit_price = float(line.get("unit_price_ht", 0))
            line_total_ht = quantity * unit_price

            total_ht += line_total_ht

            # Calculer la TVA par taux
            vat_rate = float(line.get("vat_rate", 0.0))

            if vat_rate not in vat_by_rate:
                vat_by_rate[vat_rate] = {"base_ht": 0.0, "amount": 0.0}

            vat_by_rate[vat_rate]["base_ht"] += line_total_ht
            vat_by_rate[vat_rate]["amount"] += line_total_ht * (vat_rate / 100.0)

        # Calculer le total TVA
        total_tva = sum(item["amount"] for item in vat_by_rate.values())
        total_ttc = total_ht + total_tva

        # Arrondir à 2 décimales
        result = {
            "total_ht": round(total_ht, 2),
            "total_tva": round(total_tva, 2),
            "total_ttc": round(total_ttc, 2),
            "vat_by_rate": {
                rate: {
                    "base_ht": round(values["base_ht"], 2),
                    "amount": round(values["amount"], 2)
                }
                for rate, values in vat_by_rate.items()
            }
        }

        logger.debug(f"Calculated totals: HT={result['total_ht']}, TVA={result['total_tva']}, TTC={result['total_ttc']}")

        return result

    except Exception as e:
        logger.error(f"Error calculating invoice totals: {str(e)}")
        return {"total_ht": 0.0, "total_tva": 0.0, "total_ttc": 0.0, "vat_by_rate": {}}


def verify_vat_calculation(total_ht: float, total_tva: float, vat_rate: float) -> bool:
    """
    Vérifie que le calcul de TVA est correct.

    Args:
        total_ht (float): Total HT
        total_tva (float): Total TVA déclaré
        vat_rate (float): Taux de TVA (en %, ex: 20.0)

    Returns:
        bool: True si le calcul est correct (avec tolérance)
    """
    try:
        expected_tva = total_ht * (vat_rate / 100.0)
        diff = abs(expected_tva - total_tva)

        is_correct = diff <= VAT_TOLERANCE

        if not is_correct:
            logger.warning(
                f"VAT calculation mismatch: expected {expected_tva:.2f}, "
                f"got {total_tva:.2f}, diff={diff:.2f}"
            )

        return is_correct

    except Exception as e:
        logger.error(f"Error verifying VAT calculation: {str(e)}")
        return False


# === PRIVATE HELPERS ===


def _validate_date(date_str: str) -> bool:
    """Valide qu'une chaîne est au format YYYY-MM-DD."""
    try:
        datetime.strptime(date_str, "%Y-%m-%d")
        return True
    except ValueError:
        return False


def _is_valid_number(value) -> bool:
    """Vérifie qu'une valeur peut être convertie en nombre."""
    try:
        float(value)
        return True
    except (ValueError, TypeError):
        return False


def _validate_iban(iban: str) -> bool:
    """Valide un numéro IBAN (format basique)."""
    # Supprimer les espaces
    iban = iban.replace(" ", "").upper()

    # Vérifier format basique (2 lettres + chiffres)
    if not re.match(r"^[A-Z]{2}[0-9]{2}[A-Z0-9]+$", iban):
        return False

    # Longueur pour France: 27 caractères
    if iban.startswith("FR") and len(iban) != 27:
        return False

    return True


def _validate_siret(siret: str) -> bool:
    """Valide un numéro SIRET (14 chiffres)."""
    siret = siret.replace(" ", "")
    return bool(re.match(r"^\d{14}$", siret))
