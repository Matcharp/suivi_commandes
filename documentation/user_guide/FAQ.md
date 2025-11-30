# Foire Aux Questions (FAQ)

## Questions Générales

### Qu'est-ce que ce système ?

Un système d'automatisation qui :
- Reçoit et traite automatiquement les emails des fournisseurs
- Extrait les données des PDF (bons de livraison, factures)
- Stocke les informations dans une base PostgreSQL
- Détecte les écarts entre commandes/livraisons/factures
- Suit les paiements et échéances

### Quels sont les prérequis ?

- **PostgreSQL 14+** : Base de données
- **Python 3.9+** : Scripts d'extraction
- **Node.js 16+** : Pour n8n
- **n8n** : Orchestration des workflows
- **Tesseract OCR** : Lecture des PDF scannés
- **Gmail API** : Accès aux emails

### Est-ce gratuit ?

Oui, tous les composants sont gratuits et open-source :
- PostgreSQL : Open-source
- Python : Open-source
- n8n : Open-source (version communautaire)
- Tesseract : Open-source

Seule la Gmail API a des quotas (gratuits jusqu'à un certain volume).

---

## Installation

### Combien de temps prend l'installation ?

- Installation manuelle : 2-3 heures
- Installation avec les scripts automatiques : 30-45 minutes
- Configuration et tests : 30 minutes

### Puis-je installer sur Windows ?

Oui, le système fonctionne sur Windows 10/11. Suivez [INSTALL_WINDOWS.md](../installation/INSTALL_WINDOWS.md).

### Puis-je installer sur Linux ?

Oui, compatible Ubuntu, Debian, CentOS, RHEL. Suivez [INSTALL_LINUX.md](../installation/INSTALL_LINUX.md).

### Puis-je utiliser un autre SGBD que PostgreSQL ?

Non, le système est conçu spécifiquement pour PostgreSQL (fonctions, types de données, syntaxe SQL).

### Puis-je utiliser MySQL à la place ?

Techniquement possible mais nécessite des adaptations importantes :
- Réécriture des vues
- Adaptation des types de données
- Modification des scripts Python
- Non recommandé

---

## Configuration

### Comment ajouter un nouveau fournisseur ?

1. Dans PostgreSQL :
   ```sql
   INSERT INTO supplier (name, email, active)
   VALUES ('Nouveau Fournisseur', 'contact@fournisseur.fr', true);
   ```

2. Créer un template Python dans `python_scripts/src/templates/`

3. Enregistrer le template dans `run_bl_extraction.py`

4. Redémarrer n8n

### Comment configurer plusieurs comptes Gmail ?

Dans n8n, créer plusieurs credentials Gmail OAuth2, une par compte.

Dans les workflows, dupliquer le nœud Gmail Trigger et sélectionner la bonne credential.

### Puis-je utiliser Outlook au lieu de Gmail ?

Oui, n8n supporte aussi Outlook/Microsoft 365.

Remplacer le nœud "Gmail Trigger" par "Microsoft Outlook Trigger" et configurer OAuth2 Microsoft.

### Comment changer le port PostgreSQL ?

1. Éditer `postgresql.conf` :
   ```ini
   port = 5432  # Au lieu de 8932
   ```

2. Redémarrer PostgreSQL

3. Mettre à jour la connexion dans n8n (Credentials → PostgreSQL)

4. Mettre à jour les scripts Python si nécessaire

---

## Utilisation

### Comment retraiter un email en erreur ?

**Méthode 1 : Via n8n**
1. Aller dans Executions
2. Trouver l'exécution échouée
3. Cliquer "Retry"

**Méthode 2 : Via SQL**
```sql
UPDATE email_message
SET processed = false
WHERE email_id = 123;
```
Puis relancer le workflow.

### Comment voir les factures impayées ?

```sql
SELECT * FROM v_invoice_payment_status
WHERE payment_status = 'OPEN'
ORDER BY due_date;
```

### Comment exporter des données vers Excel ?

**Méthode 1 : Depuis pgAdmin**
1. Exécuter la requête
2. Cliquer "Download as CSV"
3. Ouvrir dans Excel

**Méthode 2 : Via psql**
```bash
psql -h localhost -p 8932 -U postgres -d suivi_commande \
  -c "COPY (SELECT * FROM v_invoice_payment_status) TO STDOUT CSV HEADER" \
  > factures.csv
```

### Comment chercher une commande spécifique ?

```sql
SELECT * FROM purchase_order
WHERE order_number LIKE '%12345%';
```

Ou par fournisseur :
```sql
SELECT po.*
FROM purchase_order po
JOIN supplier s ON po.supplier_id = s.supplier_id
WHERE s.name = 'Fournisseur XYZ';
```

---

## Problèmes Courants

### Les emails ne sont pas récupérés

**Vérifications** :
1. Le workflow "01_email_processing" est-il actif ?
2. Les credentials Gmail sont-elles valides ?
3. Y a-t-il une erreur dans les Executions n8n ?
4. Le quota Gmail est-il dépassé ?

**Solution rapide** :
```javascript
// Dans n8n, tester manuellement le trigger Gmail
```

### Les PDF ne sont pas extraits

**Vérifications** :
1. Tesseract est-il installé ? `tesseract --version`
2. Le script Python fonctionne-t-il manuellement ?
   ```bash
   python python_wrapper/run_bl_extraction.py "test.pdf" 1
   ```
3. Y a-t-il un template pour ce fournisseur ?

### Les quantités sont incorrectes

Vérifier :
1. Les unités de mesure (KG, UNIT, M, L)
2. Le template d'extraction
3. La structure du PDF (tester manuellement)

### PostgreSQL ne démarre pas

**Windows** :
```cmd
services.msc
```
Vérifier que "postgresql-x64-14" est démarré.

**Linux** :
```bash
sudo systemctl status postgresql
sudo systemctl start postgresql
```

---

## Performance

### Le système peut-il gérer combien d'emails par jour ?

- Avec les paramètres par défaut : 1000-2000 emails/jour
- Avec optimisation : 5000-10000 emails/jour

Limitant :
- Quota Gmail API : 1 billion requests/day (largement suffisant)
- Performance PostgreSQL : dépend du hardware

### Comment optimiser les performances ?

1. **PostgreSQL** :
   ```sql
   VACUUM ANALYZE;
   REINDEX DATABASE suivi_commande;
   ```

2. **n8n** :
   - Augmenter l'intervalle de polling
   - Nettoyer les anciennes exécutions

3. **Python** :
   - Utiliser des caches pour les templates
   - Optimiser les regex

### La base de données grossit trop vite

Archiver les anciennes données :

```sql
-- Données de plus de 2 ans
DELETE FROM email_message
WHERE received_at < NOW() - INTERVAL '2 years';

-- Vacuum pour libérer l'espace
VACUUM FULL;
```

Ou exporter vers une base d'archive :
```bash
pg_dump -h localhost -p 8932 -U postgres -d suivi_commande \
  -t email_message \
  --where="received_at < '2022-01-01'" \
  > archive_2021.sql
```

---

## Sécurité

### Les mots de passe sont-ils sécurisés ?

**Par défaut : NON**. Le mot de passe `admin` est un exemple.

**À faire absolument** :
```sql
ALTER USER postgres PASSWORD 'mot_de_passe_complexe_ici';
```

Et mettre à jour dans :
- Credentials n8n
- Scripts Python
- Variables d'environnement

### Comment sauvegarder mes données ?

Script automatique :
```bash
# Windows
documentation\maintenance\backup_database.bat

# Linux
documentation/maintenance/backup_database.sh
```

Ou manuel :
```bash
pg_dump -h localhost -p 8932 -U postgres -d suivi_commande \
  -F c -f backup_$(date +%Y%m%d).dump
```

### Comment restaurer une sauvegarde ?

```bash
pg_restore -h localhost -p 8932 -U postgres -d suivi_commande \
  -c backup_20240115.dump
```

**ATTENTION** : `-c` supprime les données existantes.

### Puis-je accéder à la base depuis l'extérieur ?

**Par défaut : NON** (localhost uniquement).

Pour autoriser (à vos risques) :

1. Éditer `pg_hba.conf` :
   ```
   host    suivi_commande    postgres    0.0.0.0/0    md5
   ```

2. Éditer `postgresql.conf` :
   ```ini
   listen_addresses = '*'
   ```

3. Configurer un firewall
4. Utiliser des mots de passe forts
5. Envisager SSL/TLS

**Recommandation** : Utiliser un VPN plutôt que d'exposer PostgreSQL.

---

## Personnalisation

### Puis-je modifier les vues SQL ?

Oui, éditez `database/05_create_views.sql` et recréez les vues :

```sql
DROP VIEW v_order_delivery_gaps;
CREATE OR REPLACE VIEW v_order_delivery_gaps AS
-- Votre nouvelle requête
;
```

### Puis-je ajouter des champs personnalisés ?

Oui, modifiez les tables :

```sql
ALTER TABLE supplier
ADD COLUMN custom_field VARCHAR(255);
```

**ATTENTION** : Documenter les modifications pour éviter les conflits lors des mises à jour.

### Puis-je créer mes propres rapports ?

Absolument. Créez des vues personnalisées :

```sql
CREATE OR REPLACE VIEW v_mon_rapport AS
SELECT
  -- Vos colonnes
FROM -- Vos tables
WHERE -- Vos conditions
;
```

---

## Maintenance

### À quelle fréquence sauvegarder ?

Recommandations :
- **Quotidien** : Backup complet (script automatique)
- **Hebdomadaire** : Backup + test de restauration
- **Mensuel** : Archivage long terme

### Dois-je mettre à jour le système ?

**PostgreSQL** : Oui, pour les mises à jour de sécurité.

**Python packages** :
```bash
pip list --outdated
pip install --upgrade <package>
```

**n8n** :
```bash
npm update -g n8n
```

### Comment surveiller le système ?

Utiliser le script de monitoring :
```bash
python documentation/maintenance/monitor.py
```

Configurer en tâche planifiée (Windows) ou cron (Linux).

---

## Support et Ressources

### Où trouver de l'aide ?

1. **Documentation** :
   - [Manuel Utilisateur](USER_MANUAL.md)
   - [Guide de Configuration](CONFIGURATION.md)
   - [Guide de Dépannage](TROUBLESHOOTING.md)

2. **Logs** :
   - PostgreSQL : `C:\Program Files\PostgreSQL\14\data\log\`
   - n8n : `~/.n8n/logs/`
   - Python : `logs/` dans le projet

3. **Communautés** :
   - n8n Forum : https://community.n8n.io/
   - PostgreSQL : https://www.postgresql.org/support/

### Puis-je contribuer au projet ?

Oui ! Ce projet est open-source. Contributions bienvenues :
- Nouveaux templates fournisseurs
- Améliorations des scripts
- Documentation
- Corrections de bugs

### Y a-t-il une roadmap ?

Fonctionnalités prévues :
- Interface web de consultation
- API REST
- Alertes email automatiques
- Rapports PDF automatiques
- Intégration avec d'autres ERP

---

## Questions Techniques

### Pourquoi PostgreSQL et pas SQLite ?

SQLite :
- ✅ Simple, pas de serveur
- ❌ Pas de connexions concurrentes
- ❌ Pas de types avancés (JSON, ARRAY)
- ❌ Performances limitées pour gros volumes

PostgreSQL :
- ✅ Connexions concurrentes (n8n + requêtes)
- ✅ Types avancés
- ✅ Vues matérialisées
- ✅ Performances excellentes

### Pourquoi n8n et pas Zapier/Make ?

n8n :
- ✅ Open-source, gratuit
- ✅ Auto-hébergé (contrôle des données)
- ✅ Pas de limite d'exécutions
- ✅ Accès complet au code

Zapier/Make :
- ❌ Payant au-delà d'un certain volume
- ❌ Données sur leurs serveurs
- ❌ Limites strictes

### Pourquoi Python pour l'extraction ?

Python :
- ✅ Bibliothèques PDF excellentes (pdfplumber, PyPDF2)
- ✅ OCR facile (pytesseract)
- ✅ Traitement d'image (OpenCV, Pillow)
- ✅ Flexibilité pour templates personnalisés

### Puis-je utiliser Docker ?

Oui ! Dockerfile à créer :

```dockerfile
FROM python:3.9
RUN apt-get update && apt-get install -y \
    postgresql-client \
    tesseract-ocr \
    tesseract-ocr-fra
COPY python_scripts /app
WORKDIR /app
RUN pip install -r requirements.txt
CMD ["python", "run_bl_extraction.py"]
```

Pour PostgreSQL et n8n, utiliser `docker-compose`.

---

**Vous ne trouvez pas votre réponse ?**

Consultez :
- [Guide de Dépannage](TROUBLESHOOTING.md)
- [Manuel Utilisateur](USER_MANUAL.md)
- [Guide de Configuration](CONFIGURATION.md)
