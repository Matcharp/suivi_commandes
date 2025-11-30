# Scripts Python - Extraction PDF

Scripts Python pour extraire automatiquement les données des PDF de bons de livraison et factures fournisseurs.

## 📋 Table des matières

- [Installation](#installation)
- [Configuration](#configuration)
- [Utilisation](#utilisation)
- [Architecture](#architecture)
- [Templates par fournisseur](#templates-par-fournisseur)
- [Tests](#tests)
- [API](#api)

---

## 🚀 Installation

### Prérequis

- Python 3.9 ou supérieur
- PostgreSQL 12+ (configuré selon Partie 1)
- Accès aux PDF de test

### Installation des dépendances

```bash
cd python_scripts
pip install -r requirements.txt
```

### Dépendances principales

- `pdfplumber` - Extraction de texte et tableaux PDF
- `PyMuPDF` - Lecture PDF avancée
- `psycopg2` - Connexion PostgreSQL
- `pyyaml` - Configuration
- `pytest` - Tests unitaires

---

## ⚙️ Configuration

### 1. Configuration de la base de données

Éditez `config/database.ini` avec vos paramètres PostgreSQL :

```ini
[postgresql]
host = localhost
port = 8932
database = suivi_commande
user = postgres
password = admin
```

### 2. Configuration générale (optionnel)

Copiez le fichier exemple :

```bash
cp config/config.yaml.example config/config.yaml
```

Puis éditez selon vos besoins :

```yaml
# Seuils de confiance
confidence:
  delivery_note_min: 0.80  # 80% minimum pour BL
  invoice_min: 0.90        # 90% minimum pour factures

# Validation
validation:
  vat_tolerance: 0.01  # Tolérance pour calcul TVA (en euros)
```

---

## 📖 Utilisation

### Usage basique

#### Extraire un bon de livraison

```bash
python run_extraction.py chemin/vers/bl.pdf bl 1
```

Arguments :
- `chemin/vers/bl.pdf` : Chemin vers le PDF
- `bl` : Type de document (`bl` ou `invoice`)
- `1` : ID du fournisseur (1=Bruneau, 2=Office Depot, 3=Henry Schein)

#### Extraire une facture

```bash
python run_extraction.py chemin/vers/facture.pdf invoice 1
```

### Options avancées

#### Sauvegarder le résultat en JSON

```bash
python run_extraction.py bl.pdf bl 1 --output result.json
```

#### Sauvegarder dans la base de données

```bash
python run_extraction.py facture.pdf invoice 1 --save-db
```

#### Mode verbose (debug)

```bash
python run_extraction.py bl.pdf bl 1 -v
```

#### Sortie JSON uniquement (sans résumé)

```bash
python run_extraction.py bl.pdf bl 1 --json-only
```

### Utilisation programmatique

#### Extraction de bon de livraison

```python
from src.extract_delivery_note import extract_delivery_note

# Extraire les données
result = extract_delivery_note("chemin/vers/bl.pdf", supplier_id=1)

# Vérifier le succès
if result["success"]:
    print(f"Confiance: {result['confidence']:.2%}")

    # Accéder aux données
    header = result["data"]["header"]
    lines = result["data"]["lines"]

    print(f"BL n°: {header['delivery_number']}")
    print(f"Date: {header['delivery_date']}")
    print(f"Nombre de lignes: {len(lines)}")

    # Sauvegarder dans la base
    from src.utils.db_connector import save_delivery_note
    delivery_id = save_delivery_note(result["data"])
    print(f"Sauvegardé avec ID: {delivery_id}")
else:
    print(f"Erreurs: {result['errors']}")
```

#### Extraction de facture

```python
from src.extract_invoice import extract_invoice

# Extraire les données
result = extract_invoice("chemin/vers/facture.pdf", supplier_id=1)

if result["success"]:
    header = result["data"]["header"]
    totals = result["data"]["totals"]
    validation = result["validation"]

    print(f"Facture n°: {header['invoice_number']}")
    print(f"Total TTC: {totals['total_ttc']}€")

    # Vérifier la validation
    if validation["totals_match"] and validation["vat_correct"]:
        print("✓ Tous les calculs sont corrects")

    # Sauvegarder
    from src.utils.db_connector import save_invoice
    invoice_id = save_invoice(result["data"])
else:
    print(f"Erreurs: {result['errors']}")
```

---

## 🏗️ Architecture

### Structure des fichiers

```
python_scripts/
├── config/                          # Configuration
│   ├── config.yaml.example
│   ├── database.ini
│   └── logging.yaml
├── src/                             # Code source
│   ├── extract_delivery_note.py     # Extraction BL
│   ├── extract_invoice.py           # Extraction facture
│   ├── templates/                   # Templates fournisseurs
│   │   ├── bruneau.json
│   │   ├── office_depot.json
│   │   ├── henry_schein.json
│   │   └── template_manager.py
│   └── utils/                       # Utilitaires
│       ├── pdf_reader.py
│       ├── validator.py
│       ├── db_connector.py
│       └── json_formatter.py
├── tests/                           # Tests unitaires
│   ├── test_bl_extraction.py
│   ├── test_invoice_extraction.py
│   └── sample_pdfs/
├── requirements.txt
├── run_extraction.py                # Script de test manuel
└── README.md
```

### Flux d'extraction

1. **Chargement du template** : Sélection du template selon le fournisseur
2. **Extraction PDF** : Lecture du PDF et extraction via patterns
3. **Post-traitement** : Nettoyage et enrichissement des données
4. **Validation** : Vérification des données obligatoires et calculs
5. **Formatage** : Mise en forme JSON standardisée
6. **Persistance** (optionnel) : Sauvegarde en base de données

---

## 🎨 Templates par fournisseur

Les templates définissent comment extraire les données spécifiques à chaque fournisseur.

### Structure d'un template

```json
{
  "supplier_id": 1,
  "supplier_name": "Bruneau",
  "delivery_note": {
    "patterns": {
      "delivery_number": {
        "type": "regex",
        "pattern": "BL\\s*n°\\s*(\\d+)",
        "zone": {"x": 450, "y": 120, "width": 200, "height": 30}
      }
    },
    "table": {
      "start_y": 300,
      "columns": [...]
    }
  },
  "invoice": {...}
}
```

### Fournisseurs supportés

| ID | Fournisseur    | Template              |
|----|----------------|-----------------------|
| 1  | Bruneau        | `bruneau.json`        |
| 2  | Office Depot   | `office_depot.json`   |
| 3  | Henry Schein   | `henry_schein.json`   |

### Personnalisation des templates

Pour ajouter un nouveau fournisseur :

1. Créer un fichier JSON dans `src/templates/`
2. Définir les patterns d'extraction
3. Ajouter le mapping dans `template_manager.py`

---

## 🧪 Tests

### Exécuter tous les tests

```bash
pytest tests/ -v
```

### Tests spécifiques

```bash
# Tests BL uniquement
pytest tests/test_bl_extraction.py -v

# Tests factures uniquement
pytest tests/test_invoice_extraction.py -v

# Tests avec couverture
pytest tests/ --cov=src --cov-report=html
```

### Ajouter des PDFs de test

Placez vos PDFs de test dans `tests/sample_pdfs/` :

```
tests/sample_pdfs/
├── bl_bruneau_sample.pdf
├── invoice_bruneau_sample.pdf
├── bl_office_depot_sample.pdf
└── ...
```

Les tests seront automatiquement exécutés si les fichiers sont présents.

---

## 📚 API

### extract_delivery_note(pdf_path, supplier_id)

Extrait les données d'un bon de livraison.

**Paramètres :**
- `pdf_path` (str) : Chemin vers le PDF
- `supplier_id` (int) : ID du fournisseur

**Retourne :**
```python
{
    "success": bool,
    "confidence": float,        # 0.0 à 1.0
    "data": {
        "header": {
            "delivery_number": str,
            "delivery_date": str,  # YYYY-MM-DD
            "order_ref": str,
            "carrier_name": str,
            "tour_number": str,
            "weight_kg": float,
            "volume_dm3": float,
            "nb_colis": int
        },
        "lines": [
            {
                "line_number": int,
                "supplier_ref": str,
                "description": str,
                "quantity_delivered": float,
                "unit": str,
                "colis_info": str
            }
        ]
    },
    "errors": list
}
```

### extract_invoice(pdf_path, supplier_id)

Extrait les données d'une facture.

**Paramètres :**
- `pdf_path` (str) : Chemin vers le PDF
- `supplier_id` (int) : ID du fournisseur

**Retourne :**
```python
{
    "success": bool,
    "confidence": float,
    "data": {
        "header": {
            "invoice_number": str,
            "invoice_date": str,       # YYYY-MM-DD
            "due_date": str,
            "order_ref": str,
            "delivery_numbers": list,
            "customer_ref": str,
            "iban": str,
            "bic": str,
            "siret": str,
            "vat_number": str
        },
        "lines": [
            {
                "line_number": int,
                "supplier_ref": str,
                "description": str,
                "quantity_invoiced": float,
                "unit": str,
                "unit_price_ht": float,
                "vat_rate": float,
                "total_ht": float
            }
        ],
        "totals": {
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
    "validation": {
        "totals_match": bool,
        "vat_correct": bool,
        "lines_sum_match": bool,
        "errors": list
    },
    "errors": list
}
```

### Utilitaires

#### save_delivery_note(data, email_id=None)

Sauvegarde un BL dans PostgreSQL.

#### save_invoice(data, email_id=None)

Sauvegarde une facture dans PostgreSQL.

#### validate_delivery_note(data)

Valide les données d'un BL.

**Retourne :** `(is_valid, errors, confidence)`

#### validate_invoice(data)

Valide les données d'une facture.

**Retourne :** `(is_valid, errors, confidence)`

#### calculate_invoice_totals(lines)

Calcule les totaux depuis les lignes.

---

## 🐛 Dépannage

### Erreur : "No module named 'pdfplumber'"

```bash
pip install -r requirements.txt
```

### Erreur : "Connection refused" (PostgreSQL)

Vérifiez que PostgreSQL est démarré et que `config/database.ini` est correct :

```bash
psql -h localhost -p 8932 -U postgres -d suivi_commande
```

### Confiance faible (<80%)

- Vérifiez que le PDF est lisible (pas scanné en image)
- Ajustez les patterns dans le template du fournisseur
- Vérifiez les zones d'extraction (coordonnées x, y)

### Tests échoués

```bash
# Mode verbose pour plus de détails
pytest tests/ -v -s

# Tester un seul test
pytest tests/test_bl_extraction.py::TestDeliveryNoteExtraction::test_valid_delivery_note -v
```

---

## 📝 Logs

Les logs sont configurés dans `config/logging.yaml`.

Emplacement par défaut : `logs/extraction.log`

Niveaux :
- `DEBUG` : Détails complets
- `INFO` : Informations principales
- `WARNING` : Avertissements
- `ERROR` : Erreurs

---

## 🔒 Sécurité

- Ne committez jamais `config/database.ini` avec des mots de passe réels
- Utilisez des variables d'environnement en production
- Validez toujours les données extraites avant insertion en base

---

## 📄 Licence

Propriétaire - Usage interne uniquement

---

## 👥 Support

Pour toute question ou problème :
- Consultez la documentation
- Exécutez les tests
- Vérifiez les logs
