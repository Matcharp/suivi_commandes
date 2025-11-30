"""
Unit tests for invoice extraction.

Tests the extract_invoice.py module with various scenarios.
"""

import pytest
import sys
from pathlib import Path

# Add parent directory to path
sys.path.insert(0, str(Path(__file__).parent.parent))

from src.extract_invoice import extract_invoice, _post_process_invoice, _validate_invoice_calculations
from src.utils.validator import validate_invoice, calculate_invoice_totals, verify_vat_calculation


class TestInvoiceExtraction:
    """Test cases for invoice extraction"""

    def test_bruneau_invoice_extraction_sample(self):
        """Test extraction of Bruneau invoice with sample PDF"""
        sample_pdf = "tests/sample_pdfs/invoice_bruneau_sample.pdf"

        if not Path(sample_pdf).exists():
            pytest.skip("Sample PDF not found")

        result = extract_invoice(sample_pdf, supplier_id=1)

        # Verify structure
        assert "success" in result
        assert "confidence" in result
        assert "data" in result
        assert "validation" in result
        assert "errors" in result

        # Verify data structure
        assert "header" in result["data"]
        assert "lines" in result["data"]
        assert "totals" in result["data"]

        # If successful, verify content
        if result["success"]:
            assert result["confidence"] > 0.90
            assert "invoice_number" in result["data"]["header"]
            assert len(result["data"]["lines"]) > 0
            assert result["data"]["totals"]["total_ttc"] > 0
            assert result["validation"]["totals_match"] is True

    def test_office_depot_invoice_extraction_sample(self):
        """Test extraction of Office Depot invoice"""
        sample_pdf = "tests/sample_pdfs/invoice_office_depot_sample.pdf"

        if not Path(sample_pdf).exists():
            pytest.skip("Sample PDF not found")

        result = extract_invoice(sample_pdf, supplier_id=2)

        assert "success" in result
        assert "data" in result
        assert "validation" in result

    def test_henry_schein_invoice_extraction_sample(self):
        """Test extraction of Henry Schein invoice"""
        sample_pdf = "tests/sample_pdfs/invoice_henry_schein_sample.pdf"

        if not Path(sample_pdf).exists():
            pytest.skip("Sample PDF not found")

        result = extract_invoice(sample_pdf, supplier_id=3)

        assert "success" in result
        assert "data" in result

    def test_missing_pdf_file(self):
        """Test handling of missing PDF file"""
        with pytest.raises(FileNotFoundError):
            extract_invoice("nonexistent.pdf", supplier_id=1)

    def test_invalid_supplier_id(self):
        """Test handling of invalid supplier ID"""
        with pytest.raises(ValueError):
            extract_invoice("dummy.pdf", supplier_id=0)

    def test_post_process_invoice(self):
        """Test post-processing of invoice data"""
        header = {
            "invoice_number": "INV-001",
            "invoice_date": "2024-11-20",
            "due_date": "2024-12-20",
            "iban": None  # Should be removed
        }

        lines = [
            {
                "line_number": None,  # Should be auto-numbered
                "supplier_ref": "REF-001",
                "description": "Product 1",
                "quantity_invoiced": 10.0,
                "unit_price_ht": 50.0
                # total_ht should be calculated
            }
        ]

        totals = {
            "total_ht": "1250.50",  # String should be converted to float
            "total_tva": 250.1,
            "total_ttc": "1500.60"
        }

        header_clean, lines_clean, totals_clean = _post_process_invoice(header, lines, totals)

        # Header should not have None values
        assert "iban" not in header_clean or header_clean.get("iban") is None

        # Lines should be numbered and total calculated
        assert lines_clean[0]["line_number"] == 1
        assert "total_ht" in lines_clean[0]
        assert lines_clean[0]["total_ht"] == 500.0  # 10 * 50

        # Default VAT rate should be added
        assert "vat_rate" in lines_clean[0]
        assert lines_clean[0]["vat_rate"] == 20.0

        # Totals should be converted to float
        assert isinstance(totals_clean["total_ht"], float)
        assert totals_clean["total_ht"] == 1250.50


class TestInvoiceValidation:
    """Test cases for invoice validation"""

    def test_valid_invoice(self):
        """Test validation of a valid invoice"""
        data = {
            "header": {
                "invoice_number": "INV-001",
                "invoice_date": "2024-11-20",
                "due_date": "2024-12-20"
            },
            "lines": [
                {
                    "line_number": 1,
                    "supplier_ref": "REF-001",
                    "description": "Product 1",
                    "quantity_invoiced": 10.0,
                    "unit_price_ht": 100.0,
                    "vat_rate": 20.0,
                    "total_ht": 1000.0
                }
            ],
            "totals": {
                "total_ht": 1000.0,
                "total_tva": 200.0,
                "total_ttc": 1200.0
            }
        }

        is_valid, errors, confidence = validate_invoice(data)

        assert is_valid is True
        assert len(errors) == 0
        assert confidence >= 0.90

    def test_missing_invoice_number(self):
        """Test validation with missing invoice number"""
        data = {
            "header": {
                "invoice_date": "2024-11-20",
                "due_date": "2024-12-20"
            },
            "lines": [
                {
                    "supplier_ref": "REF-001",
                    "description": "Product 1",
                    "quantity_invoiced": 10.0,
                    "unit_price_ht": 100.0
                }
            ],
            "totals": {
                "total_ht": 1000.0,
                "total_tva": 200.0,
                "total_ttc": 1200.0
            }
        }

        is_valid, errors, confidence = validate_invoice(data)

        assert is_valid is False
        assert any("invoice_number" in err for err in errors)

    def test_totals_mismatch(self):
        """Test validation with incorrect totals"""
        data = {
            "header": {
                "invoice_number": "INV-001",
                "invoice_date": "2024-11-20",
                "due_date": "2024-12-20"
            },
            "lines": [
                {
                    "supplier_ref": "REF-001",
                    "description": "Product 1",
                    "quantity_invoiced": 10.0,
                    "unit_price_ht": 100.0
                }
            ],
            "totals": {
                "total_ht": 1000.0,
                "total_tva": 200.0,
                "total_ttc": 1500.0  # Wrong! Should be 1200.0
            }
        }

        is_valid, errors, confidence = validate_invoice(data)

        # Should detect the mismatch
        assert any("mismatch" in err.lower() for err in errors)


class TestInvoiceCalculations:
    """Test cases for invoice calculations"""

    def test_calculate_invoice_totals(self):
        """Test calculation of invoice totals from lines"""
        lines = [
            {
                "quantity_invoiced": 10.0,
                "unit_price_ht": 100.0,
                "vat_rate": 20.0
            },
            {
                "quantity_invoiced": 5.0,
                "unit_price_ht": 50.0,
                "vat_rate": 20.0
            }
        ]

        totals = calculate_invoice_totals(lines)

        assert totals["total_ht"] == 1250.0  # (10*100) + (5*50)
        assert totals["total_tva"] == 250.0  # 1250 * 0.20
        assert totals["total_ttc"] == 1500.0  # 1250 + 250

    def test_calculate_with_multiple_vat_rates(self):
        """Test calculation with multiple VAT rates"""
        lines = [
            {
                "quantity_invoiced": 10.0,
                "unit_price_ht": 100.0,
                "vat_rate": 20.0
            },
            {
                "quantity_invoiced": 10.0,
                "unit_price_ht": 100.0,
                "vat_rate": 10.0
            }
        ]

        totals = calculate_invoice_totals(lines)

        assert totals["total_ht"] == 2000.0
        # VAT: 1000*0.20 + 1000*0.10 = 200 + 100 = 300
        assert totals["total_tva"] == 300.0
        assert totals["total_ttc"] == 2300.0

        # Check VAT details
        assert 20.0 in totals["vat_by_rate"]
        assert 10.0 in totals["vat_by_rate"]
        assert totals["vat_by_rate"][20.0]["amount"] == 200.0
        assert totals["vat_by_rate"][10.0]["amount"] == 100.0

    def test_verify_vat_calculation_correct(self):
        """Test VAT verification with correct values"""
        result = verify_vat_calculation(
            total_ht=1000.0,
            total_tva=200.0,
            vat_rate=20.0
        )

        assert result is True

    def test_verify_vat_calculation_incorrect(self):
        """Test VAT verification with incorrect values"""
        result = verify_vat_calculation(
            total_ht=1000.0,
            total_tva=250.0,  # Wrong! Should be 200
            vat_rate=20.0
        )

        assert result is False

    def test_verify_vat_calculation_with_tolerance(self):
        """Test VAT verification within tolerance"""
        # 1000 * 0.20 = 200, but we pass 200.005 (within 0.01 tolerance)
        result = verify_vat_calculation(
            total_ht=1000.0,
            total_tva=200.005,
            vat_rate=20.0
        )

        assert result is True

    def test_validate_invoice_calculations(self):
        """Test comprehensive calculation validation"""
        lines = [
            {
                "quantity_invoiced": 10.0,
                "unit_price_ht": 100.0,
                "vat_rate": 20.0,
                "total_ht": 1000.0
            }
        ]

        totals = {
            "total_ht": 1000.0,
            "total_tva": 200.0,
            "total_ttc": 1200.0
        }

        validation = _validate_invoice_calculations(lines, totals)

        assert validation["totals_match"] is True
        assert validation["vat_correct"] is True
        assert validation["lines_sum_match"] is True
        assert len(validation["errors"]) == 0


# Run tests if executed directly
if __name__ == "__main__":
    pytest.main([__file__, "-v"])
