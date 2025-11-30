"""
Unit tests for delivery note extraction.

Tests the extract_delivery_note.py module with various scenarios.
"""

import pytest
import sys
from pathlib import Path

# Add parent directory to path
sys.path.insert(0, str(Path(__file__).parent.parent))

from src.extract_delivery_note import extract_delivery_note, _post_process_delivery_note
from src.utils.validator import validate_delivery_note


class TestDeliveryNoteExtraction:
    """Test cases for delivery note extraction"""

    def test_bruneau_bl_extraction_sample(self):
        """Test extraction of Bruneau delivery note with sample PDF"""
        # NOTE: This test requires a sample PDF file
        sample_pdf = "tests/sample_pdfs/bl_bruneau_sample.pdf"

        if not Path(sample_pdf).exists():
            pytest.skip("Sample PDF not found")

        result = extract_delivery_note(sample_pdf, supplier_id=1)

        # Verify structure
        assert "success" in result
        assert "confidence" in result
        assert "data" in result
        assert "errors" in result

        # Verify data structure
        assert "header" in result["data"]
        assert "lines" in result["data"]

        # If successful, verify content
        if result["success"]:
            assert result["confidence"] > 0.80
            assert "delivery_number" in result["data"]["header"]
            assert len(result["data"]["lines"]) > 0

    def test_office_depot_bl_extraction_sample(self):
        """Test extraction of Office Depot delivery note"""
        sample_pdf = "tests/sample_pdfs/bl_office_depot_sample.pdf"

        if not Path(sample_pdf).exists():
            pytest.skip("Sample PDF not found")

        result = extract_delivery_note(sample_pdf, supplier_id=2)

        assert "success" in result
        assert "data" in result

    def test_henry_schein_bl_extraction_sample(self):
        """Test extraction of Henry Schein delivery note"""
        sample_pdf = "tests/sample_pdfs/bl_henry_schein_sample.pdf"

        if not Path(sample_pdf).exists():
            pytest.skip("Sample PDF not found")

        result = extract_delivery_note(sample_pdf, supplier_id=3)

        assert "success" in result
        assert "data" in result

    def test_missing_pdf_file(self):
        """Test handling of missing PDF file"""
        with pytest.raises(FileNotFoundError):
            extract_delivery_note("nonexistent.pdf", supplier_id=1)

    def test_invalid_supplier_id(self):
        """Test handling of invalid supplier ID"""
        # Create a dummy file path (doesn't matter if it exists)
        with pytest.raises(ValueError):
            extract_delivery_note("dummy.pdf", supplier_id=-1)

    def test_post_process_delivery_note(self):
        """Test post-processing of delivery note data"""
        header = {
            "delivery_number": "BL-001",
            "delivery_date": "2024-11-20",
            "order_ref": "CMD-123",
            "carrier_name": None,  # Should be removed
            "": "value"  # Empty key should be handled
        }

        lines = [
            {
                "line_number": None,  # Should be auto-numbered
                "supplier_ref": "REF-001",
                "description": "Product 1",
                "quantity_delivered": 10.0
            },
            {
                "line_number": 2,
                "supplier_ref": "",  # Empty
                "description": "Product 2",
                "quantity_delivered": 5.0
            },
            {
                "line_number": 3,
                "supplier_ref": None,
                "description": None,  # Should be filtered out
                "quantity_delivered": None
            }
        ]

        header_clean, lines_clean = _post_process_delivery_note(header, lines)

        # Header should not have None values
        assert header_clean.get("carrier_name") is None or "carrier_name" not in header_clean

        # Lines should be numbered
        assert lines_clean[0]["line_number"] == 1
        assert lines_clean[1]["line_number"] == 2

        # Empty line should be filtered
        assert len(lines_clean) == 2


class TestDeliveryNoteValidation:
    """Test cases for delivery note validation"""

    def test_valid_delivery_note(self):
        """Test validation of a valid delivery note"""
        data = {
            "header": {
                "delivery_number": "BL-001",
                "delivery_date": "2024-11-20",
                "order_ref": "CMD-123"
            },
            "lines": [
                {
                    "line_number": 1,
                    "supplier_ref": "REF-001",
                    "description": "Product 1",
                    "quantity_delivered": 10.0
                }
            ]
        }

        is_valid, errors, confidence = validate_delivery_note(data)

        assert is_valid is True
        assert len(errors) == 0
        assert confidence >= 0.80

    def test_missing_delivery_number(self):
        """Test validation with missing delivery number"""
        data = {
            "header": {
                "delivery_date": "2024-11-20"
            },
            "lines": [
                {
                    "supplier_ref": "REF-001",
                    "description": "Product 1",
                    "quantity_delivered": 10.0
                }
            ]
        }

        is_valid, errors, confidence = validate_delivery_note(data)

        assert is_valid is False
        assert any("delivery_number" in err for err in errors)
        assert confidence < 1.0

    def test_invalid_date_format(self):
        """Test validation with invalid date format"""
        data = {
            "header": {
                "delivery_number": "BL-001",
                "delivery_date": "20/11/2024",  # Wrong format
            },
            "lines": [
                {
                    "supplier_ref": "REF-001",
                    "description": "Product 1",
                    "quantity_delivered": 10.0
                }
            ]
        }

        is_valid, errors, confidence = validate_delivery_note(data)

        assert is_valid is False
        assert any("delivery_date" in err.lower() for err in errors)

    def test_no_lines(self):
        """Test validation with no lines"""
        data = {
            "header": {
                "delivery_number": "BL-001",
                "delivery_date": "2024-11-20"
            },
            "lines": []
        }

        is_valid, errors, confidence = validate_delivery_note(data)

        assert is_valid is False
        assert any("lines" in err.lower() for err in errors)

    def test_line_missing_quantity(self):
        """Test validation with line missing quantity"""
        data = {
            "header": {
                "delivery_number": "BL-001",
                "delivery_date": "2024-11-20"
            },
            "lines": [
                {
                    "line_number": 1,
                    "supplier_ref": "REF-001",
                    "description": "Product 1"
                    # quantity_delivered missing
                }
            ]
        }

        is_valid, errors, confidence = validate_delivery_note(data)

        assert is_valid is False
        assert any("quantity" in err.lower() for err in errors)


# Run tests if executed directly
if __name__ == "__main__":
    pytest.main([__file__, "-v"])
