"""
Template manager for supplier-specific PDF extraction patterns.
Manages loading and applying templates for different suppliers.
"""

import json
import logging
import os
import re
from typing import Dict, List, Optional
from pathlib import Path

from ..utils.pdf_reader import read_pdf_text, read_pdf_zone, read_pdf_table

logger = logging.getLogger(__name__)

# Map supplier IDs to template filenames
SUPPLIER_TEMPLATES = {
    1: "bruneau.json",
    2: "office_depot.json",
    3: "henry_schein.json"
}


def load_template(supplier_id: int) -> Optional[Dict]:
    """
    Charge le template JSON pour un fournisseur.

    Args:
        supplier_id (int): ID du fournisseur

    Returns:
        dict: Template chargé ou None si non trouvé

    Example:
        >>> template = load_template(1)  # Load Bruneau template
        >>> print(template['supplier_name'])
    """
    try:
        if supplier_id not in SUPPLIER_TEMPLATES:
            logger.warning(f"No template found for supplier_id {supplier_id}")
            return None

        # Déterminer le chemin du template
        template_file = SUPPLIER_TEMPLATES[supplier_id]
        template_dir = Path(__file__).parent
        template_path = template_dir / template_file

        if not template_path.exists():
            logger.error(f"Template file not found: {template_path}")
            return None

        # Charger le template JSON
        with open(template_path, 'r', encoding='utf-8') as f:
            template = json.load(f)

        logger.info(f"Loaded template for supplier {supplier_id}: {template.get('supplier_name')}")
        return template

    except Exception as e:
        logger.error(f"Error loading template for supplier {supplier_id}: {str(e)}")
        return None


def get_all_templates() -> Dict[int, Dict]:
    """
    Retourne tous les templates disponibles.

    Returns:
        dict: {supplier_id: template_data, ...}

    Example:
        >>> templates = get_all_templates()
        >>> for supplier_id, template in templates.items():
        >>>     print(f"{supplier_id}: {template['supplier_name']}")
    """
    all_templates = {}

    for supplier_id in SUPPLIER_TEMPLATES.keys():
        template = load_template(supplier_id)
        if template:
            all_templates[supplier_id] = template

    logger.info(f"Loaded {len(all_templates)} templates")
    return all_templates


def apply_template(pdf_path: str, template: Dict, doc_type: str) -> Dict:
    """
    Applique un template à un PDF pour extraire les données.

    Args:
        pdf_path (str): Chemin vers le fichier PDF
        template (dict): Template à appliquer
        doc_type (str): Type de document ('delivery_note' ou 'invoice')

    Returns:
        dict: Données extraites {
            "header": {...},
            "lines": [...],
            "totals": {...}  # seulement pour invoice
        }

    Example:
        >>> template = load_template(1)
        >>> data = apply_template("bl.pdf", template, "delivery_note")
    """
    try:
        if doc_type not in template:
            logger.error(f"Document type '{doc_type}' not found in template")
            return {"header": {}, "lines": []}

        doc_template = template[doc_type]

        # Extraire l'en-tête
        header = _extract_header(pdf_path, doc_template.get("patterns", {}))

        # Extraire les lignes (tableau)
        lines = _extract_table_lines(pdf_path, doc_template.get("table", {}))

        result = {
            "header": header,
            "lines": lines
        }

        # Pour les factures, extraire aussi les totaux (déjà dans header)
        if doc_type == "invoice":
            result["totals"] = _extract_totals_from_header(header)

        logger.info(f"Applied template: extracted {len(lines)} lines")
        return result

    except Exception as e:
        logger.error(f"Error applying template: {str(e)}")
        return {"header": {}, "lines": []}


def _extract_header(pdf_path: str, patterns: Dict) -> Dict:
    """
    Extrait les champs d'en-tête selon les patterns définis.

    Args:
        pdf_path (str): Chemin vers le PDF
        patterns (dict): Dictionnaire des patterns à extraire

    Returns:
        dict: Champs d'en-tête extraits
    """
    header = {}

    for field_name, pattern_config in patterns.items():
        try:
            pattern = pattern_config.get("pattern")
            zone = pattern_config.get("zone")

            # Déterminer la zone de recherche
            if zone:
                # Zone spécifique
                page = 0
                # Les valeurs Y négatives signifient "depuis le bas"
                if zone.get("y", 0) < 0:
                    # On va chercher dans tout le PDF pour simplifier
                    text = read_pdf_text(pdf_path, page=page)
                else:
                    text = read_pdf_zone(pdf_path, page, zone)
            else:
                # Chercher dans tout le document (première page)
                text = read_pdf_text(pdf_path, page=0)

            # Appliquer le pattern regex
            if pattern:
                match = re.search(pattern, text, re.IGNORECASE | re.MULTILINE)
                if match:
                    value = match.group(1).strip()

                    # Nettoyer la valeur
                    value = _clean_extracted_value(value, field_name)

                    header[field_name] = value
                    logger.debug(f"Extracted {field_name}: {value}")
                else:
                    logger.debug(f"Pattern not found for {field_name}")
                    header[field_name] = None

        except Exception as e:
            logger.warning(f"Error extracting field {field_name}: {str(e)}")
            header[field_name] = None

    return header


def _extract_table_lines(pdf_path: str, table_config: Dict) -> List[Dict]:
    """
    Extrait les lignes d'un tableau selon la configuration.

    Args:
        pdf_path (str): Chemin vers le PDF
        table_config (dict): Configuration du tableau

    Returns:
        list: Liste des lignes extraites
    """
    lines = []

    try:
        start_y = table_config.get("start_y", 300)
        columns = table_config.get("columns", [])

        if not columns:
            logger.warning("No columns defined in table config")
            return lines

        # Extraire le tableau
        table_data = read_pdf_table(pdf_path, page=0, start_y=start_y)

        if not table_data:
            logger.warning("No table data extracted")
            return lines

        # Mapper les colonnes
        for row_idx, row in enumerate(table_data):
            # Ignorer les lignes d'en-tête (première ligne généralement)
            if row_idx == 0:
                continue

            # Ignorer les lignes vides
            if not any(cell.strip() for cell in row):
                continue

            line = {}
            for col_idx, column_def in enumerate(columns):
                field_name = column_def.get("name")

                # Récupérer la valeur de la colonne
                if col_idx < len(row):
                    value = row[col_idx].strip()
                    # Nettoyer et convertir la valeur
                    value = _clean_extracted_value(value, field_name)
                    line[field_name] = value
                else:
                    line[field_name] = None

            # Ajouter la ligne si elle contient au moins supplier_ref ou description
            if line.get("supplier_ref") or line.get("description"):
                lines.append(line)

        logger.debug(f"Extracted {len(lines)} table lines")

    except Exception as e:
        logger.error(f"Error extracting table lines: {str(e)}")

    return lines


def _extract_totals_from_header(header: Dict) -> Dict:
    """
    Extrait les totaux depuis les champs d'en-tête (pour factures).

    Args:
        header (dict): En-tête extrait

    Returns:
        dict: Totaux structurés
    """
    totals = {
        "total_ht": header.get("total_ht"),
        "total_tva": header.get("total_tva"),
        "total_ttc": header.get("total_ttc"),
        "total_discount_ht": header.get("total_discount_ht"),
        "shipping_fees_ht": header.get("shipping_fees_ht"),
        "vat_details": []
    }

    # Nettoyer les None du header pour éviter duplication
    for key in list(totals.keys()):
        if key in header:
            del header[key]

    return totals


def _clean_extracted_value(value: str, field_name: str):
    """
    Nettoie et convertit une valeur extraite selon son type.

    Args:
        value (str): Valeur brute extraite
        field_name (str): Nom du champ (pour déterminer le type)

    Returns:
        Valeur nettoyée (str, int, float, ou list)
    """
    if not value or value == "":
        return None

    # Nettoyer les espaces multiples
    value = re.sub(r'\s+', ' ', value).strip()

    # Déterminer le type selon le nom du champ
    # Nombres entiers
    if field_name in ['line_number', 'nb_colis']:
        try:
            # Extraire les chiffres
            digits = re.sub(r'[^\d]', '', value)
            return int(digits) if digits else None
        except ValueError:
            return None

    # Nombres décimaux (quantités, prix, poids, volume)
    elif field_name in ['quantity_delivered', 'quantity_invoiced', 'unit_price_ht',
                        'total_ht', 'vat_rate', 'weight_kg', 'volume_dm3',
                        'total_tva', 'total_ttc', 'total_discount_ht', 'shipping_fees_ht']:
        try:
            # Nettoyer: enlever espaces, remplacer virgule par point
            cleaned = value.replace(' ', '').replace(',', '.')
            # Enlever les caractères non-numériques sauf point et moins
            cleaned = re.sub(r'[^\d.-]', '', cleaned)
            return float(cleaned) if cleaned else None
        except ValueError:
            return None

    # Dates
    elif field_name in ['delivery_date', 'invoice_date', 'due_date']:
        # Convertir au format YYYY-MM-DD
        return _normalize_date(value)

    # Listes (delivery_numbers peut être multiple)
    elif field_name == 'delivery_numbers':
        # Séparer par virgule ou point-virgule
        numbers = re.split(r'[,;]', value)
        return [n.strip() for n in numbers if n.strip()]

    # IBAN - enlever les espaces
    elif field_name == 'iban':
        return value.replace(' ', '').upper()

    # SIRET - enlever les espaces
    elif field_name == 'siret':
        return value.replace(' ', '').replace('-', '')

    # Chaînes de caractères par défaut
    else:
        return value


def _normalize_date(date_str: str) -> Optional[str]:
    """
    Normalise une date au format YYYY-MM-DD.

    Args:
        date_str (str): Date au format DD/MM/YYYY ou autre

    Returns:
        str: Date au format YYYY-MM-DD ou None
    """
    try:
        # Essayer différents formats
        # Format DD/MM/YYYY ou DD-MM-YYYY
        match = re.match(r'(\d{2})[/-](\d{2})[/-](\d{4})', date_str)
        if match:
            day, month, year = match.groups()
            return f"{year}-{month}-{day}"

        # Format YYYY/MM/DD ou YYYY-MM-DD
        match = re.match(r'(\d{4})[/-](\d{2})[/-](\d{2})', date_str)
        if match:
            year, month, day = match.groups()
            return f"{year}-{month}-{day}"

        logger.warning(f"Unable to parse date: {date_str}")
        return None

    except Exception as e:
        logger.error(f"Error normalizing date {date_str}: {str(e)}")
        return None
