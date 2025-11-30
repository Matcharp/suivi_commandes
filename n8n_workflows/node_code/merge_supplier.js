/**
 * n8n Code Node - Merge Supplier Data
 *
 * Purpose: Merge supplier information from DB with email data
 * Input:
 *   - Prepared data from "Code - Prepare Supplier Lookup" node
 *   - Supplier data from PostgreSQL query
 * Output: Email items with supplier_id and supplier_name
 *
 * Multi-item processing: YES (from PostgreSQL results)
 */

// Récupérer les données préparées (node précédent)
const prepData = $('Code - Prepare Supplier Lookup').first().json;

// Récupérer les résultats de la requête supplier
const suppliers = $input.all();

// Créer un map email → supplier pour lookup rapide
const supplierMap = {};
suppliers.forEach(sup => {
  const email = (sup.json.sender_email || '').toLowerCase();
  supplierMap[email] = {
    supplier_id: sup.json.supplier_id,
    supplier_name: sup.json.supplier_name
  };
});

// Merger les données supplier avec chaque email
const results = [];
prepData.original_items.forEach(item => {
  const email = (item.json.sender_email || '').toLowerCase();

  // Lookup supplier
  const supplier = supplierMap[email] || {
    supplier_id: null,
    supplier_name: null
  };

  // Ajouter les infos supplier
  results.push({
    json: {
      ...item.json,
      supplier_id: supplier.supplier_id,
      supplier_name: supplier.supplier_name,
      processed: false
    }
  });
});

return results;
