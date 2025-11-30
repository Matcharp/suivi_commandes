#!/usr/bin/env python3
"""
Script de test manuel pour extractions PDF.

Usage:
    python run_extraction.py <pdf_path> <type> <supplier_id> [options]

Examples:
    # Extract delivery note from Bruneau
    python run_extraction.py ./bl.pdf bl 1

    # Extract invoice from Office Depot and save to JSON
    python run_extraction.py ./invoice.pdf invoice 2 --output result.json

    # Extract and save to database
    python run_extraction.py ./invoice.pdf invoice 1 --save-db

    # Verbose mode
    python run_extraction.py ./bl.pdf bl 1 -v
"""

import sys
import json
import argparse
import logging
from pathlib import Path

# Add src to path
sys.path.insert(0, str(Path(__file__).parent))

from src.extract_delivery_note import extract_delivery_note
from src.extract_invoice import extract_invoice
from src.utils.json_formatter import save_json_to_file


def setup_logging(verbose: bool = False):
    """Configure logging based on verbosity"""
    level = logging.DEBUG if verbose else logging.INFO
    logging.basicConfig(
        level=level,
        format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
    )


def print_summary(result: dict, doc_type: str):
    """Print a summary of the extraction result"""
    print("\n" + "=" * 80)
    print(f"  EXTRACTION SUMMARY - {doc_type.upper()}")
    print("=" * 80)

    # Status
    status = "✓ SUCCESS" if result["success"] else "✗ FAILED"
    print(f"\nStatus: {status}")
    print(f"Confidence: {result['confidence']:.2%}")

    # Supplier info
    if "supplier_name" in result:
        print(f"Supplier: {result['supplier_name']} (ID: {result['supplier_id']})")

    # Header info
    header = result["data"]["header"]
    if doc_type == "bl":
        print(f"\nDelivery Number: {header.get('delivery_number', 'N/A')}")
        print(f"Delivery Date: {header.get('delivery_date', 'N/A')}")
        print(f"Order Reference: {header.get('order_ref', 'N/A')}")
    else:  # invoice
        print(f"\nInvoice Number: {header.get('invoice_number', 'N/A')}")
        print(f"Invoice Date: {header.get('invoice_date', 'N/A')}")
        print(f"Due Date: {header.get('due_date', 'N/A')}")

    # Lines info
    lines = result["data"]["lines"]
    print(f"\nLines extracted: {len(lines)}")

    if lines:
        print("\nFirst 3 lines:")
        for idx, line in enumerate(lines[:3], 1):
            ref = line.get("supplier_ref", "N/A")
            desc = line.get("description", "N/A")
            qty = line.get("quantity_delivered") or line.get("quantity_invoiced", "N/A")
            print(f"  {idx}. {ref} - {desc} (Qty: {qty})")

    # Totals for invoice
    if doc_type == "invoice" and "totals" in result["data"]:
        totals = result["data"]["totals"]
        print(f"\nTotals:")
        print(f"  HT:  {totals.get('total_ht', 0):.2f} €")
        print(f"  TVA: {totals.get('total_tva', 0):.2f} €")
        print(f"  TTC: {totals.get('total_ttc', 0):.2f} €")

        # Validation
        if "validation" in result:
            val = result["validation"]
            print(f"\nValidation:")
            print(f"  Totals match: {'✓' if val.get('totals_match') else '✗'}")
            print(f"  VAT correct: {'✓' if val.get('vat_correct') else '✗'}")
            print(f"  Lines sum match: {'✓' if val.get('lines_sum_match') else '✗'}")

    # Errors
    if result["errors"]:
        print(f"\nErrors ({len(result['errors'])}):")
        for err in result["errors"][:5]:  # Show first 5
            print(f"  - {err}")
        if len(result["errors"]) > 5:
            print(f"  ... and {len(result['errors']) - 5} more")

    print("\n" + "=" * 80 + "\n")


def main():
    """Main entry point"""
    parser = argparse.ArgumentParser(
        description="Extract data from PDF (delivery notes or invoices)",
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog="""
Examples:
  %(prog)s ./bl.pdf bl 1
  %(prog)s ./invoice.pdf invoice 2 --output result.json
  %(prog)s ./invoice.pdf invoice 1 --save-db -v

Supplier IDs:
  1 = Bruneau
  2 = Office Depot
  3 = Henry Schein
        """
    )

    parser.add_argument(
        "pdf_path",
        help="Path to the PDF file"
    )

    parser.add_argument(
        "type",
        choices=["bl", "invoice", "delivery_note"],
        help="Document type: 'bl' or 'delivery_note' for delivery notes, 'invoice' for invoices"
    )

    parser.add_argument(
        "supplier_id",
        type=int,
        help="Supplier ID (1=Bruneau, 2=Office Depot, 3=Henry Schein)"
    )

    parser.add_argument(
        "--output", "-o",
        help="Save result to JSON file"
    )

    parser.add_argument(
        "--save-db",
        action="store_true",
        help="Save extracted data to database"
    )

    parser.add_argument(
        "--verbose", "-v",
        action="store_true",
        help="Enable verbose logging"
    )

    parser.add_argument(
        "--json-only",
        action="store_true",
        help="Output only JSON (no summary)"
    )

    args = parser.parse_args()

    # Setup logging
    setup_logging(args.verbose)

    # Validate PDF file exists
    pdf_path = Path(args.pdf_path)
    if not pdf_path.exists():
        print(f"Error: PDF file not found: {args.pdf_path}", file=sys.stderr)
        sys.exit(1)

    # Determine document type
    doc_type = "bl" if args.type in ["bl", "delivery_note"] else "invoice"

    try:
        # Extract data
        print(f"\nExtracting {doc_type.upper()} from: {args.pdf_path}")
        print(f"Supplier ID: {args.supplier_id}\n")

        if doc_type == "bl":
            result = extract_delivery_note(str(pdf_path), args.supplier_id)
        else:
            result = extract_invoice(str(pdf_path), args.supplier_id)

        # Output
        if args.json_only:
            # JSON only
            print(json.dumps(result, indent=2, ensure_ascii=False))
        else:
            # Print summary
            print_summary(result, doc_type)

            # Also print JSON if verbose
            if args.verbose:
                print("Full JSON output:")
                print(json.dumps(result, indent=2, ensure_ascii=False))

        # Save to file if requested
        if args.output:
            save_json_to_file(result, args.output)
            print(f"✓ Result saved to: {args.output}")

        # Save to database if requested
        if args.save_db:
            if not result["success"]:
                print("✗ Cannot save to database: extraction failed", file=sys.stderr)
                sys.exit(1)

            try:
                if doc_type == "bl":
                    from src.utils.db_connector import save_delivery_note
                    record_id = save_delivery_note(result["data"])
                    print(f"✓ Delivery note saved to database with ID: {record_id}")
                else:
                    from src.utils.db_connector import save_invoice
                    record_id = save_invoice(result["data"])
                    print(f"✓ Invoice saved to database with ID: {record_id}")

            except Exception as e:
                print(f"✗ Error saving to database: {str(e)}", file=sys.stderr)
                if args.verbose:
                    import traceback
                    traceback.print_exc()
                sys.exit(1)

        # Exit with appropriate code
        sys.exit(0 if result["success"] else 1)

    except FileNotFoundError as e:
        print(f"Error: {str(e)}", file=sys.stderr)
        sys.exit(1)

    except ValueError as e:
        print(f"Error: {str(e)}", file=sys.stderr)
        sys.exit(1)

    except KeyboardInterrupt:
        print("\n\nInterrupted by user", file=sys.stderr)
        sys.exit(130)

    except Exception as e:
        print(f"Unexpected error: {str(e)}", file=sys.stderr)
        if args.verbose:
            import traceback
            traceback.print_exc()
        sys.exit(1)


if __name__ == "__main__":
    main()
