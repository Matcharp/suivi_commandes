"""
PDF Reader utilities for extracting text and tables from PDF documents.
Supports both pdfplumber and PyMuPDF for robust extraction.
"""

import logging
from typing import Dict, List, Optional, Tuple
import pdfplumber
import fitz  # PyMuPDF

logger = logging.getLogger(__name__)


def read_pdf_text(pdf_path: str, page: int = None) -> str:
    """
    Extrait tout le texte du PDF ou d'une page spécifique.

    Args:
        pdf_path (str): Chemin vers le fichier PDF
        page (int, optional): Numéro de page (0-indexed). Si None, extrait toutes les pages.

    Returns:
        str: Texte extrait du PDF

    Raises:
        FileNotFoundError: Si le fichier PDF n'existe pas
        Exception: Si erreur lors de la lecture
    """
    try:
        logger.debug(f"Reading PDF text from: {pdf_path}")

        with pdfplumber.open(pdf_path) as pdf:
            if page is not None:
                if page >= len(pdf.pages):
                    raise ValueError(f"Page {page} does not exist (total pages: {len(pdf.pages)})")
                text = pdf.pages[page].extract_text() or ""
            else:
                text = ""
                for p in pdf.pages:
                    page_text = p.extract_text() or ""
                    text += page_text + "\n"

        logger.debug(f"Extracted {len(text)} characters from PDF")
        return text

    except FileNotFoundError:
        logger.error(f"PDF file not found: {pdf_path}")
        raise
    except Exception as e:
        logger.error(f"Error reading PDF {pdf_path}: {str(e)}")
        raise


def read_pdf_zone(pdf_path: str, page: int, zone: Dict[str, float]) -> str:
    """
    Extrait le texte d'une zone spécifique du PDF.

    Args:
        pdf_path (str): Chemin vers le fichier PDF
        page (int): Numéro de page (0-indexed)
        zone (dict): Zone à extraire avec clés 'x', 'y', 'width', 'height'
                     Coordonnées en points (1/72 inch)

    Returns:
        str: Texte extrait de la zone

    Example:
        >>> zone = {"x": 100, "y": 200, "width": 300, "height": 50}
        >>> text = read_pdf_zone("invoice.pdf", 0, zone)
    """
    try:
        logger.debug(f"Reading PDF zone from page {page}: {zone}")

        with pdfplumber.open(pdf_path) as pdf:
            if page >= len(pdf.pages):
                raise ValueError(f"Page {page} does not exist")

            pdf_page = pdf.pages[page]

            # Définir le bbox (left, top, right, bottom)
            bbox = (
                zone['x'],
                zone['y'],
                zone['x'] + zone['width'],
                zone['y'] + zone['height']
            )

            # Extraire la zone
            cropped = pdf_page.crop(bbox)
            text = cropped.extract_text() or ""

        logger.debug(f"Extracted {len(text)} characters from zone")
        return text.strip()

    except Exception as e:
        logger.error(f"Error reading PDF zone: {str(e)}")
        return ""


def read_pdf_table(pdf_path: str, page: int, start_y: int = None,
                   table_settings: Dict = None) -> List[List[str]]:
    """
    Extrait un tableau depuis une position Y spécifique ou détecte automatiquement.

    Args:
        pdf_path (str): Chemin vers le fichier PDF
        page (int): Numéro de page (0-indexed)
        start_y (int, optional): Position Y de départ du tableau
        table_settings (dict, optional): Paramètres pdfplumber pour la détection

    Returns:
        list: Liste de lignes, chaque ligne est une liste de cellules

    Example:
        >>> table = read_pdf_table("invoice.pdf", 0, start_y=300)
        >>> for row in table:
        >>>     print(row)
    """
    try:
        logger.debug(f"Reading table from page {page}, start_y={start_y}")

        with pdfplumber.open(pdf_path) as pdf:
            if page >= len(pdf.pages):
                raise ValueError(f"Page {page} does not exist")

            pdf_page = pdf.pages[page]

            # Si start_y spécifié, crop la page
            if start_y is not None:
                bbox = (0, start_y, pdf_page.width, pdf_page.height)
                pdf_page = pdf_page.crop(bbox)

            # Paramètres de détection de table
            settings = table_settings or {
                "vertical_strategy": "lines",
                "horizontal_strategy": "lines",
                "intersection_tolerance": 3,
            }

            # Extraire les tables
            tables = pdf_page.extract_tables(table_settings=settings)

            if not tables:
                logger.warning("No tables found in the specified area")
                return []

            # Prendre la première table trouvée
            table = tables[0]

            # Nettoyer les cellules
            cleaned_table = []
            for row in table:
                cleaned_row = [cell.strip() if cell else "" for cell in row]
                cleaned_table.append(cleaned_row)

            logger.debug(f"Extracted table with {len(cleaned_table)} rows")
            return cleaned_table

    except Exception as e:
        logger.error(f"Error reading table: {str(e)}")
        return []


def detect_tables(pdf_path: str, page: int = 0) -> List[Dict]:
    """
    Détecte automatiquement tous les tableaux dans une page PDF.

    Args:
        pdf_path (str): Chemin vers le fichier PDF
        page (int): Numéro de page (0-indexed)

    Returns:
        list: Liste de dictionnaires avec infos sur chaque table:
              {
                  "bbox": (x0, y0, x1, y1),
                  "data": [[cell, ...], ...],
                  "rows": int,
                  "cols": int
              }
    """
    try:
        logger.debug(f"Detecting tables in page {page}")

        detected_tables = []

        with pdfplumber.open(pdf_path) as pdf:
            if page >= len(pdf.pages):
                raise ValueError(f"Page {page} does not exist")

            pdf_page = pdf.pages[page]
            tables = pdf_page.find_tables()

            for idx, table in enumerate(tables):
                table_data = table.extract()

                # Nettoyer les données
                cleaned_data = []
                for row in table_data:
                    cleaned_row = [cell.strip() if cell else "" for cell in row]
                    cleaned_data.append(cleaned_row)

                table_info = {
                    "bbox": table.bbox,
                    "data": cleaned_data,
                    "rows": len(cleaned_data),
                    "cols": len(cleaned_data[0]) if cleaned_data else 0
                }

                detected_tables.append(table_info)
                logger.debug(f"Table {idx}: {table_info['rows']}x{table_info['cols']} at {table.bbox}")

        logger.info(f"Detected {len(detected_tables)} tables in page {page}")
        return detected_tables

    except Exception as e:
        logger.error(f"Error detecting tables: {str(e)}")
        return []


def get_pdf_metadata(pdf_path: str) -> Dict:
    """
    Extrait les métadonnées du PDF.

    Args:
        pdf_path (str): Chemin vers le fichier PDF

    Returns:
        dict: Métadonnées du PDF (author, title, pages, etc.)
    """
    try:
        with pdfplumber.open(pdf_path) as pdf:
            metadata = {
                "pages": len(pdf.pages),
                "metadata": pdf.metadata or {},
            }

            # Ajouter dimensions de la première page
            if pdf.pages:
                first_page = pdf.pages[0]
                metadata["page_width"] = first_page.width
                metadata["page_height"] = first_page.height

        return metadata

    except Exception as e:
        logger.error(f"Error getting PDF metadata: {str(e)}")
        return {}


def extract_text_with_positions(pdf_path: str, page: int = 0) -> List[Dict]:
    """
    Extrait le texte avec les positions de chaque mot (utile pour le debugging).

    Args:
        pdf_path (str): Chemin vers le fichier PDF
        page (int): Numéro de page (0-indexed)

    Returns:
        list: Liste de dictionnaires {text, x0, y0, x1, y1} pour chaque mot
    """
    try:
        with pdfplumber.open(pdf_path) as pdf:
            if page >= len(pdf.pages):
                raise ValueError(f"Page {page} does not exist")

            pdf_page = pdf.pages[page]
            words = pdf_page.extract_words()

        logger.debug(f"Extracted {len(words)} words with positions")
        return words

    except Exception as e:
        logger.error(f"Error extracting text with positions: {str(e)}")
        return []
