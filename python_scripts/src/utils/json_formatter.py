"""
JSON formatter utilities for standardizing extraction output.
"""

import json
import logging
from datetime import datetime, date
from decimal import Decimal
from typing import Any, Dict, List

logger = logging.getLogger(__name__)


class CustomJSONEncoder(json.JSONEncoder):
    """Encodeur JSON personnalisé pour gérer les types Python spéciaux."""

    def default(self, obj):
        if isinstance(obj, (datetime, date)):
            return obj.isoformat()
        if isinstance(obj, Decimal):
            return float(obj)
        return super().default(obj)


def format_delivery_note_output(header: Dict, lines: List[Dict], confidence: float, errors: List[str] = None) -> Dict:
    """
    Formate la sortie JSON standardisée pour un bon de livraison.

    Args:
        header (dict): En-tête du BL
        lines (list): Lignes du BL
        confidence (float): Score de confiance
        errors (list, optional): Liste des erreurs

    Returns:
        dict: Structure JSON standardisée
    """
    try:
        output = {
            "success": len(errors or []) == 0 and confidence >= 0.80,
            "confidence": round(confidence, 4),
            "data": {
                "header": _clean_dict(header),
                "lines": [_clean_dict(line) for line in lines]
            },
            "errors": errors or []
        }

        logger.debug(f"Formatted delivery note output: {len(lines)} lines, confidence={confidence:.2%}")

        return output

    except Exception as e:
        logger.error(f"Error formatting delivery note output: {str(e)}")
        return {
            "success": False,
            "confidence": 0.0,
            "data": {"header": {}, "lines": []},
            "errors": [f"Formatting error: {str(e)}"]
        }


def format_invoice_output(header: Dict, lines: List[Dict], totals: Dict,
                          validation: Dict, confidence: float, errors: List[str] = None) -> Dict:
    """
    Formate la sortie JSON standardisée pour une facture.

    Args:
        header (dict): En-tête de la facture
        lines (list): Lignes de la facture
        totals (dict): Totaux de la facture
        validation (dict): Résultats de validation
        confidence (float): Score de confiance
        errors (list, optional): Liste des erreurs

    Returns:
        dict: Structure JSON standardisée
    """
    try:
        output = {
            "success": len(errors or []) == 0 and confidence >= 0.90,
            "confidence": round(confidence, 4),
            "data": {
                "header": _clean_dict(header),
                "lines": [_clean_dict(line) for line in lines],
                "totals": _clean_dict(totals)
            },
            "validation": validation,
            "errors": errors or []
        }

        logger.debug(f"Formatted invoice output: {len(lines)} lines, confidence={confidence:.2%}")

        return output

    except Exception as e:
        logger.error(f"Error formatting invoice output: {str(e)}")
        return {
            "success": False,
            "confidence": 0.0,
            "data": {"header": {}, "lines": [], "totals": {}},
            "validation": {},
            "errors": [f"Formatting error: {str(e)}"]
        }


def to_json_string(data: Dict, pretty: bool = True) -> str:
    """
    Convertit un dictionnaire en chaîne JSON.

    Args:
        data (dict): Données à convertir
        pretty (bool): Si True, formate avec indentation

    Returns:
        str: Chaîne JSON
    """
    try:
        if pretty:
            return json.dumps(data, indent=2, ensure_ascii=False, cls=CustomJSONEncoder)
        else:
            return json.dumps(data, ensure_ascii=False, cls=CustomJSONEncoder)

    except Exception as e:
        logger.error(f"Error converting to JSON string: {str(e)}")
        return "{}"


def save_json_to_file(data: Dict, file_path: str, pretty: bool = True):
    """
    Sauvegarde des données JSON dans un fichier.

    Args:
        data (dict): Données à sauvegarder
        file_path (str): Chemin du fichier
        pretty (bool): Si True, formate avec indentation

    Raises:
        Exception: Si erreur lors de la sauvegarde
    """
    try:
        with open(file_path, 'w', encoding='utf-8') as f:
            if pretty:
                json.dump(data, f, indent=2, ensure_ascii=False, cls=CustomJSONEncoder)
            else:
                json.dump(data, f, ensure_ascii=False, cls=CustomJSONEncoder)

        logger.info(f"Saved JSON to file: {file_path}")

    except Exception as e:
        logger.error(f"Error saving JSON to file: {str(e)}")
        raise


def load_json_from_file(file_path: str) -> Dict:
    """
    Charge des données JSON depuis un fichier.

    Args:
        file_path (str): Chemin du fichier

    Returns:
        dict: Données chargées

    Raises:
        Exception: Si erreur lors du chargement
    """
    try:
        with open(file_path, 'r', encoding='utf-8') as f:
            data = json.load(f)

        logger.info(f"Loaded JSON from file: {file_path}")
        return data

    except Exception as e:
        logger.error(f"Error loading JSON from file: {str(e)}")
        raise


# === PRIVATE HELPERS ===


def _clean_dict(d: Dict) -> Dict:
    """
    Nettoie un dictionnaire en supprimant les valeurs None et en convertissant les types.

    Args:
        d (dict): Dictionnaire à nettoyer

    Returns:
        dict: Dictionnaire nettoyé
    """
    cleaned = {}

    for key, value in d.items():
        # Ignorer les valeurs None
        if value is None:
            continue

        # Nettoyer les chaînes
        if isinstance(value, str):
            value = value.strip()
            if value == "":
                continue

        # Convertir les Decimal en float
        if isinstance(value, Decimal):
            value = float(value)

        # Convertir les dates en string ISO
        if isinstance(value, (datetime, date)):
            value = value.isoformat()

        # Récursif pour les dictionnaires
        if isinstance(value, dict):
            value = _clean_dict(value)

        # Récursif pour les listes
        if isinstance(value, list):
            value = [_clean_dict(item) if isinstance(item, dict) else item for item in value]

        cleaned[key] = value

    return cleaned


def _round_monetary_value(value: Any) -> float:
    """
    Arrondit une valeur monétaire à 2 décimales.

    Args:
        value: Valeur à arrondir

    Returns:
        float: Valeur arrondie
    """
    try:
        return round(float(value), 2)
    except (ValueError, TypeError):
        return 0.0
