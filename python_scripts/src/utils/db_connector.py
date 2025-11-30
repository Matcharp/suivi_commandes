"""
Database connector for PostgreSQL.
Handles connection management and data persistence.
"""

import logging
import json
from configparser import ConfigParser
from typing import Dict, Optional, Any
import psycopg2
from psycopg2.extras import RealDictCursor, Json

logger = logging.getLogger(__name__)


def get_db_config(config_file: str = "config/database.ini", section: str = "postgresql") -> Dict[str, str]:
    """
    Lit la configuration de la base de données depuis un fichier INI.

    Args:
        config_file (str): Chemin vers le fichier de configuration
        section (str): Section à lire dans le fichier INI

    Returns:
        dict: Configuration de la base de données

    Raises:
        Exception: Si le fichier ou la section n'existe pas
    """
    parser = ConfigParser()
    parser.read(config_file)

    db_config = {}
    if parser.has_section(section):
        params = parser.items(section)
        for param in params:
            db_config[param[0]] = param[1]
    else:
        raise Exception(f"Section {section} not found in {config_file}")

    return db_config


def get_db_connection(config_file: str = "config/database.ini"):
    """
    Crée et retourne une connexion PostgreSQL.

    Args:
        config_file (str): Chemin vers le fichier de configuration

    Returns:
        psycopg2.connection: Connexion à la base de données

    Example:
        >>> conn = get_db_connection()
        >>> cursor = conn.cursor()
        >>> cursor.execute("SELECT version()")
        >>> conn.close()
    """
    try:
        # Lire la configuration
        db_config = get_db_config(config_file)

        # Connexion à PostgreSQL
        logger.debug(f"Connecting to PostgreSQL at {db_config.get('host')}:{db_config.get('port')}")
        conn = psycopg2.connect(**db_config)

        logger.info("Database connection established")
        return conn

    except Exception as e:
        logger.error(f"Error connecting to database: {str(e)}")
        raise


def save_delivery_note(data: Dict, email_id: Optional[int] = None, config_file: str = "config/database.ini") -> int:
    """
    Insère un bon de livraison dans la base de données.

    Args:
        data (dict): Données du BL avec structure {"header": {...}, "lines": [...]}
        email_id (int, optional): ID de l'email source
        config_file (str): Chemin vers le fichier de configuration

    Returns:
        int: ID du bon de livraison créé

    Raises:
        Exception: Si erreur lors de l'insertion
    """
    conn = None
    cursor = None

    try:
        conn = get_db_connection(config_file)
        cursor = conn.cursor()

        header = data.get("header", {})
        lines = data.get("lines", [])

        # Insérer l'en-tête du bon de livraison
        insert_header = """
            INSERT INTO delivery_notes (
                email_id, delivery_number, delivery_date, order_ref,
                carrier_name, tour_number, weight_kg, volume_dm3, nb_colis,
                raw_data
            ) VALUES (
                %s, %s, %s, %s, %s, %s, %s, %s, %s, %s
            ) RETURNING id;
        """

        cursor.execute(insert_header, (
            email_id,
            header.get("delivery_number"),
            header.get("delivery_date"),
            header.get("order_ref"),
            header.get("carrier_name"),
            header.get("tour_number"),
            header.get("weight_kg"),
            header.get("volume_dm3"),
            header.get("nb_colis"),
            Json(data)
        ))

        delivery_id = cursor.fetchone()[0]
        logger.info(f"Inserted delivery note with ID: {delivery_id}")

        # Insérer les lignes du bon de livraison
        insert_line = """
            INSERT INTO delivery_note_lines (
                delivery_note_id, line_number, supplier_ref, description,
                quantity_delivered, unit, colis_info
            ) VALUES (%s, %s, %s, %s, %s, %s, %s);
        """

        for line in lines:
            cursor.execute(insert_line, (
                delivery_id,
                line.get("line_number"),
                line.get("supplier_ref"),
                line.get("description"),
                line.get("quantity_delivered"),
                line.get("unit"),
                line.get("colis_info")
            ))

        logger.info(f"Inserted {len(lines)} lines for delivery note {delivery_id}")

        # Commit la transaction
        conn.commit()

        return delivery_id

    except Exception as e:
        if conn:
            conn.rollback()
        logger.error(f"Error saving delivery note: {str(e)}")
        raise

    finally:
        if cursor:
            cursor.close()
        if conn:
            conn.close()


def save_invoice(data: Dict, email_id: Optional[int] = None, config_file: str = "config/database.ini") -> int:
    """
    Insère une facture dans la base de données.

    Args:
        data (dict): Données de la facture avec structure:
                     {"header": {...}, "lines": [...], "totals": {...}}
        email_id (int, optional): ID de l'email source
        config_file (str): Chemin vers le fichier de configuration

    Returns:
        int: ID de la facture créée

    Raises:
        Exception: Si erreur lors de l'insertion
    """
    conn = None
    cursor = None

    try:
        conn = get_db_connection(config_file)
        cursor = conn.cursor()

        header = data.get("header", {})
        lines = data.get("lines", [])
        totals = data.get("totals", {})

        # Insérer l'en-tête de la facture
        insert_header = """
            INSERT INTO invoices (
                email_id, invoice_number, invoice_date, due_date,
                order_ref, customer_ref, iban, bic, siret, vat_number,
                total_ht, total_discount_ht, shipping_fees_ht,
                total_tva, total_ttc, raw_data
            ) VALUES (
                %s, %s, %s, %s, %s, %s, %s, %s, %s, %s,
                %s, %s, %s, %s, %s, %s
            ) RETURNING id;
        """

        cursor.execute(insert_header, (
            email_id,
            header.get("invoice_number"),
            header.get("invoice_date"),
            header.get("due_date"),
            header.get("order_ref"),
            header.get("customer_ref"),
            header.get("iban"),
            header.get("bic"),
            header.get("siret"),
            header.get("vat_number"),
            totals.get("total_ht"),
            totals.get("total_discount_ht"),
            totals.get("shipping_fees_ht"),
            totals.get("total_tva"),
            totals.get("total_ttc"),
            Json(data)
        ))

        invoice_id = cursor.fetchone()[0]
        logger.info(f"Inserted invoice with ID: {invoice_id}")

        # Insérer les lignes de la facture
        insert_line = """
            INSERT INTO invoice_lines (
                invoice_id, line_number, supplier_ref, description,
                quantity_invoiced, unit, unit_price_ht, vat_rate, total_ht
            ) VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s);
        """

        for line in lines:
            cursor.execute(insert_line, (
                invoice_id,
                line.get("line_number"),
                line.get("supplier_ref"),
                line.get("description"),
                line.get("quantity_invoiced"),
                line.get("unit"),
                line.get("unit_price_ht"),
                line.get("vat_rate"),
                line.get("total_ht")
            ))

        logger.info(f"Inserted {len(lines)} lines for invoice {invoice_id}")

        # Insérer les détails de TVA
        vat_details = totals.get("vat_details", [])
        if vat_details:
            insert_vat = """
                INSERT INTO invoice_vat_details (
                    invoice_id, vat_rate, base_ht, vat_amount
                ) VALUES (%s, %s, %s, %s);
            """

            for vat_detail in vat_details:
                cursor.execute(insert_vat, (
                    invoice_id,
                    vat_detail.get("rate"),
                    vat_detail.get("base_ht"),
                    vat_detail.get("amount")
                ))

            logger.info(f"Inserted {len(vat_details)} VAT details for invoice {invoice_id}")

        # Lier aux BL si spécifié
        delivery_numbers = header.get("delivery_numbers", [])
        if delivery_numbers:
            # Récupérer les IDs des BL
            for delivery_number in delivery_numbers:
                cursor.execute(
                    "SELECT id FROM delivery_notes WHERE delivery_number = %s",
                    (delivery_number,)
                )
                result = cursor.fetchone()

                if result:
                    delivery_note_id = result[0]
                    cursor.execute(
                        "INSERT INTO invoice_delivery_links (invoice_id, delivery_note_id) VALUES (%s, %s)",
                        (invoice_id, delivery_note_id)
                    )
                    logger.debug(f"Linked invoice {invoice_id} to delivery note {delivery_note_id}")

        # Commit la transaction
        conn.commit()

        return invoice_id

    except Exception as e:
        if conn:
            conn.rollback()
        logger.error(f"Error saving invoice: {str(e)}")
        raise

    finally:
        if cursor:
            cursor.close()
        if conn:
            conn.close()


def update_attachment_status(attachment_id: int, status: str, extracted_data: Dict = None,
                              config_file: str = "config/database.ini"):
    """
    Met à jour le statut d'une pièce jointe.

    Args:
        attachment_id (int): ID de la pièce jointe
        status (str): Nouveau statut ('pending', 'processed', 'error')
        extracted_data (dict, optional): Données extraites
        config_file (str): Chemin vers le fichier de configuration

    Raises:
        Exception: Si erreur lors de la mise à jour
    """
    conn = None
    cursor = None

    try:
        conn = get_db_connection(config_file)
        cursor = conn.cursor()

        update_sql = """
            UPDATE email_attachments
            SET extraction_status = %s,
                extracted_data = %s,
                processed_at = CURRENT_TIMESTAMP
            WHERE id = %s;
        """

        cursor.execute(update_sql, (
            status,
            Json(extracted_data) if extracted_data else None,
            attachment_id
        ))

        conn.commit()
        logger.info(f"Updated attachment {attachment_id} status to {status}")

    except Exception as e:
        if conn:
            conn.rollback()
        logger.error(f"Error updating attachment status: {str(e)}")
        raise

    finally:
        if cursor:
            cursor.close()
        if conn:
            conn.close()


def get_supplier_by_id(supplier_id: int, config_file: str = "config/database.ini") -> Optional[Dict]:
    """
    Récupère les informations d'un fournisseur par son ID.

    Args:
        supplier_id (int): ID du fournisseur
        config_file (str): Chemin vers le fichier de configuration

    Returns:
        dict: Informations du fournisseur ou None si non trouvé
    """
    conn = None
    cursor = None

    try:
        conn = get_db_connection(config_file)
        cursor = conn.cursor(cursor_factory=RealDictCursor)

        cursor.execute("SELECT * FROM suppliers WHERE id = %s", (supplier_id,))
        supplier = cursor.fetchone()

        return dict(supplier) if supplier else None

    except Exception as e:
        logger.error(f"Error getting supplier: {str(e)}")
        return None

    finally:
        if cursor:
            cursor.close()
        if conn:
            conn.close()


def find_delivery_note_by_number(delivery_number: str, config_file: str = "config/database.ini") -> Optional[int]:
    """
    Recherche un bon de livraison par son numéro.

    Args:
        delivery_number (str): Numéro du bon de livraison
        config_file (str): Chemin vers le fichier de configuration

    Returns:
        int: ID du bon de livraison ou None si non trouvé
    """
    conn = None
    cursor = None

    try:
        conn = get_db_connection(config_file)
        cursor = conn.cursor()

        cursor.execute(
            "SELECT id FROM delivery_notes WHERE delivery_number = %s",
            (delivery_number,)
        )

        result = cursor.fetchone()
        return result[0] if result else None

    except Exception as e:
        logger.error(f"Error finding delivery note: {str(e)}")
        return None

    finally:
        if cursor:
            cursor.close()
        if conn:
            conn.close()
