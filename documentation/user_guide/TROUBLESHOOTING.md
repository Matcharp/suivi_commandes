# Guide de Dépannage

Ce guide présente les problèmes courants et leurs solutions.

---

## Problèmes PostgreSQL

### ❌ Connexion refusée

**Symptôme** :
```
psql: error: connection to server at "localhost" (127.0.0.1), port 8932 failed:
Connection refused
```

**Solutions** :

1. **Vérifier que PostgreSQL est démarré**

   Windows :
   ```cmd
   services.msc
   ```
   Chercher "postgresql-x64-14" et vérifier qu'il est "Démarré"

   Linux :
   ```bash
   sudo systemctl status postgresql
   sudo systemctl start postgresql
   ```

2. **Vérifier le port**

   ```bash
   netstat -ano | findstr :8932  # Windows
   sudo lsof -i :8932            # Linux
   ```

   Si rien, PostgreSQL n'écoute pas sur ce port.
   Vérifier `postgresql.conf` :
   ```
   port = 8932
   ```

3. **Vérifier pg_hba.conf**

   Doit contenir :
   ```
   host    all    all    127.0.0.1/32    md5
   ```

### ❌ Mot de passe incorrect

**Symptôme** :
```
psql: error: FATAL: password authentication failed for user "postgres"
```

**Solutions** :

1. **Réinitialiser le mot de passe**

   Windows :
   ```cmd
   psql -U postgres
   ALTER USER postgres PASSWORD 'admin';
   ```

   Linux :
   ```bash
   sudo -u postgres psql
   ALTER USER postgres PASSWORD 'admin';
   ```

2. **Vérifier la variable d'environnement**

   ```bash
   echo %PGPASSWORD%    # Windows
   echo $PGPASSWORD     # Linux
   ```

### ❌ Base de données inexistante

**Symptôme** :
```
psql: error: FATAL: database "suivi_commande" does not exist
```

**Solution** :

```bash
psql -h localhost -p 8932 -U postgres
CREATE DATABASE suivi_commande;
\q
```

Puis exécuter les scripts SQL :
```bash
cd database
psql -h localhost -p 8932 -U postgres -d suivi_commande -f 01_create_schema.sql
# ... etc
```

### ❌ Table inexistante

**Symptôme** :
```sql
ERROR:  relation "email_message" does not exist
```

**Solution** :

Réexécuter les scripts SQL dans l'ordre :
```bash
cd database
for file in *.sql; do
    psql -h localhost -p 8932 -U postgres -d suivi_commande -f "$file"
done
```

---

## Problèmes n8n

### ❌ n8n ne démarre pas

**Symptôme** :
```
Error: listen EADDRINUSE: address already in use :::5678
```

**Solutions** :

1. **Port déjà utilisé**

   Windows :
   ```cmd
   netstat -ano | findstr :5678
   taskkill /F /PID <PID>
   ```

   Linux :
   ```bash
   sudo lsof -i :5678
   sudo kill <PID>
   ```

2. **Vérifier Node.js**

   ```bash
   node --version  # Doit être >= 16
   npm --version
   ```

   Si version trop ancienne :
   ```bash
   npm install -g n  # Node version manager
   n stable
   ```

### ❌ Workflow n'apparaît pas

**Symptôme** : Après import, le workflow est vide

**Solutions** :

1. **Vérifier le format JSON**

   Le fichier doit commencer par :
   ```json
   {
     "name": "01_Email_Processing",
     "nodes": [
       ...
     ]
   }
   ```

2. **Réimporter avec "Import from URL"**

   Si le fichier est corrompu localement.

### ❌ Credentials Gmail invalides

**Symptôme** :
```
Error: invalid_grant: Token has been expired or revoked
```

**Solutions** :

1. **Recréer les credentials OAuth2**

   Dans n8n :
   - Supprimer l'ancienne credential
   - En créer une nouvelle
   - Autoriser à nouveau

2. **Vérifier les scopes**

   Doivent inclure :
   - `https://www.googleapis.com/auth/gmail.readonly`
   - `https://www.googleapis.com/auth/gmail.modify`

3. **Vérifier dans Google Cloud Console**

   - L'application est bien autorisée
   - Les scopes sont configurés
   - L'écran de consentement est publié

### ❌ Workflow en erreur "Database error"

**Symptôme** :
```
Error executing query: connection to server at "localhost", port 8932 failed
```

**Solutions** :

1. **Vérifier la credential PostgreSQL**

   Dans n8n, tester la connexion :
   - Aller dans Credentials → PostgreSQL
   - Cliquer "Test Connection"

2. **Vérifier que PostgreSQL est accessible**

   ```bash
   psql -h localhost -p 8932 -U postgres -d suivi_commande -c "SELECT 1;"
   ```

---

## Problèmes Python

### ❌ Module non trouvé

**Symptôme** :
```
ModuleNotFoundError: No module named 'psycopg2'
```

**Solutions** :

1. **Installer le module**

   ```bash
   pip install psycopg2-binary
   ```

2. **Installer tous les modules**

   ```bash
   cd python_scripts
   pip install -r requirements.txt
   ```

3. **Vérifier l'environnement virtuel (Linux)**

   ```bash
   source python_scripts/venv/bin/activate
   pip list
   ```

### ❌ Tesseract non trouvé

**Symptôme** :
```
TesseractNotFoundError: tesseract is not installed or it's not in your PATH
```

**Solutions** :

1. **Windows**

   - Télécharger : https://github.com/UB-Mannheim/tesseract/wiki
   - Installer dans `C:\Program Files\Tesseract-OCR`
   - Ajouter au PATH système
   - Redémarrer l'invite de commandes

   Ou configurer dans le script :
   ```python
   import pytesseract
   pytesseract.pytesseract.tesseract_cmd = r'C:\Program Files\Tesseract-OCR\tesseract.exe'
   ```

2. **Linux**

   ```bash
   sudo apt install tesseract-ocr tesseract-ocr-fra
   ```

   Vérifier :
   ```bash
   tesseract --version
   ```

### ❌ Erreur d'encodage PDF

**Symptôme** :
```
UnicodeDecodeError: 'utf-8' codec can't decode byte 0xff in position 0
```

**Solutions** :

1. **Vérifier que le fichier est un PDF**

   ```bash
   file chemin/fichier.pdf
   ```

2. **Essayer avec pdfplumber au lieu de PyPDF2**

   ```python
   import pdfplumber
   with pdfplumber.open(pdf_path) as pdf:
       text = pdf.pages[0].extract_text()
   ```

3. **Utiliser OCR si PDF scanné**

   ```python
   import pytesseract
   from pdf2image import convert_from_path

   images = convert_from_path(pdf_path)
   text = pytesseract.image_to_string(images[0], lang='fra')
   ```

### ❌ Script Python ne retourne rien

**Symptôme** : Le workflow n8n reçoit une sortie vide

**Solutions** :

1. **Vérifier la sortie du script**

   Tester manuellement :
   ```bash
   python python_wrapper/run_bl_extraction.py "test.pdf" 1
   ```

   Doit retourner du JSON :
   ```json
   {"delivery_number": "BL-001", ...}
   ```

2. **Vérifier que le script fait bien un `print()`**

   ```python
   import json
   result = extract_data(pdf_path)
   print(json.dumps(result))  # IMPORTANT
   ```

3. **Vérifier les erreurs**

   Rediriger stderr :
   ```bash
   python script.py 2>error.log
   ```

---

## Problèmes d'Extraction PDF

### ❌ Données mal extraites

**Symptôme** : Les quantités ou prix sont incorrects

**Solutions** :

1. **Débugger le template**

   Ajouter des prints dans le template :
   ```python
   print(f"DEBUG: Text extrait = {text[:500]}", file=sys.stderr)
   print(f"DEBUG: Regex match = {match}", file=sys.stderr)
   ```

2. **Vérifier la structure du PDF**

   ```python
   import pdfplumber
   with pdfplumber.open(pdf_path) as pdf:
       # Afficher tout le texte
       print(pdf.pages[0].extract_text())

       # Afficher les tables détectées
       tables = pdf.pages[0].extract_tables()
       for table in tables:
           print(table)
   ```

3. **Adapter les regex**

   Tester les regex séparément :
   ```python
   import re
   text = "BL N° 12345"
   match = re.search(r'BL\s+N°\s+(\d+)', text)
   print(match.group(1))  # 12345
   ```

### ❌ OCR ne fonctionne pas

**Symptôme** : Le texte extrait est vide ou illisible

**Solutions** :

1. **Vérifier la langue**

   ```python
   text = pytesseract.image_to_string(image, lang='fra')
   ```

   Vérifier que le pack français est installé :
   ```bash
   tesseract --list-langs
   ```

2. **Améliorer la qualité de l'image**

   ```python
   import cv2
   import numpy as np
   from PIL import Image

   # Convertir PDF en image
   image = convert_from_path(pdf_path)[0]

   # Convertir en numpy array
   img = np.array(image)

   # Convertir en niveaux de gris
   gray = cv2.cvtColor(img, cv2.COLOR_BGR2GRAY)

   # Améliorer le contraste
   _, binary = cv2.threshold(gray, 150, 255, cv2.THRESH_BINARY)

   # OCR
   text = pytesseract.image_to_string(binary, lang='fra')
   ```

3. **Augmenter la résolution**

   ```python
   images = convert_from_path(pdf_path, dpi=300)  # Au lieu de 200
   ```

---

## Problèmes de Données

### ❌ Doublons détectés

**Symptôme** :
```sql
ERROR: duplicate key value violates unique constraint "unique_delivery_number"
```

**Solutions** :

1. **Vérifier si le BL existe déjà**

   ```sql
   SELECT * FROM delivery_note WHERE delivery_number = 'BL-12345';
   ```

2. **Mettre à jour au lieu d'insérer**

   Dans le workflow, ajouter une condition :
   ```sql
   INSERT INTO delivery_note (...)
   VALUES (...)
   ON CONFLICT (delivery_number)
   DO UPDATE SET updated_at = NOW();
   ```

### ❌ Écarts détectés

**Symptôme** : Les vues `v_order_delivery_gaps` montrent des écarts

**Solutions** :

1. **Vérifier les unités de mesure**

   ```sql
   SELECT
     po.product_ref,
     po.quantity as qty_commande,
     po.unit as unit_commande,
     dn.quantity as qty_livree,
     dn.unit as unit_livree
   FROM purchase_order_item po
   JOIN delivery_note_item dn ON po.product_ref = dn.product_ref;
   ```

   Si les unités diffèrent (KG vs UNIT), convertir.

2. **Vérifier les références produits**

   ```sql
   -- Produits en commande mais pas livrés
   SELECT product_ref
   FROM purchase_order_item
   WHERE product_ref NOT IN (SELECT product_ref FROM delivery_note_item);
   ```

3. **Corriger manuellement**

   ```sql
   UPDATE delivery_note_item
   SET quantity = 100  -- Bonne quantité
   WHERE delivery_item_id = 123;
   ```

---

## Problèmes de Performance

### ❌ Requêtes lentes

**Symptôme** : Les requêtes prennent plus de 5 secondes

**Solutions** :

1. **Analyser la requête**

   ```sql
   EXPLAIN ANALYZE
   SELECT * FROM email_message WHERE received_at > '2024-01-01';
   ```

2. **Vérifier les index**

   ```sql
   SELECT * FROM pg_indexes WHERE tablename = 'email_message';
   ```

   Créer des index manquants :
   ```sql
   CREATE INDEX idx_email_received ON email_message(received_at);
   ```

3. **Nettoyer les anciennes données**

   ```sql
   -- Archiver les emails de plus de 1 an
   DELETE FROM email_message
   WHERE received_at < NOW() - INTERVAL '1 year';
   ```

### ❌ n8n ralentit avec le temps

**Symptôme** : Les workflows deviennent de plus en plus lents

**Solutions** :

1. **Nettoyer les anciennes exécutions**

   Dans n8n :
   - Settings → Executions
   - Définir une limite : 1000 exécutions max
   - Activer "Prune old executions"

2. **Optimiser PostgreSQL**

   ```sql
   VACUUM ANALYZE;
   REINDEX DATABASE suivi_commande;
   ```

---

## Problèmes Gmail API

### ❌ Quota dépassé

**Symptôme** :
```
Error: User-rate limit exceeded. Retry after 2024-01-15T10:00:00Z
```

**Solutions** :

1. **Augmenter l'intervalle de polling**

   Dans le workflow Gmail Trigger :
   - Passer de 1 minute à 5 minutes

2. **Demander une augmentation de quota**

   Dans Google Cloud Console :
   - IAM & Admin → Quotas
   - Filtrer "Gmail API"
   - Demander une augmentation

### ❌ Emails non récupérés

**Symptôme** : Certains emails ne sont pas traités

**Solutions** :

1. **Vérifier les filtres**

   Dans le workflow, vérifier les conditions :
   ```javascript
   // Vérifier que le filtre n'est pas trop restrictif
   $json.from.includes('fournisseur') ||
   $json.subject.includes('BL') ||
   $json.hasAttachment === true
   ```

2. **Vérifier les labels Gmail**

   Le workflow peut ignorer certains labels.

3. **Test manuel**

   Dans n8n, exécuter le workflow manuellement :
   - Cliquer "Execute Workflow"
   - Vérifier les résultats

---

## Support

Si le problème persiste :

1. **Collecter les informations**

   - Version PostgreSQL : `psql --version`
   - Version Python : `python --version`
   - Version n8n : `n8n --version`
   - Logs d'erreur complets

2. **Vérifier les logs**

   - PostgreSQL : `C:\Program Files\PostgreSQL\14\data\log\` (Windows)
   - n8n : `~/.n8n/logs/`
   - Python : `logs/` dans le projet

3. **Consulter la FAQ**

   Voir [FAQ.md](FAQ.md) pour d'autres questions courantes.
