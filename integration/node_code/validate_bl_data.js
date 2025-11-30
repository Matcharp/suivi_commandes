/**
 * Validation des données de Bon de Livraison
 *
 * Ce code peut être utilisé dans un node "Code" de n8n pour valider
 * les données extraites d'un bon de livraison.
 *
 * Input attendu: $input.item.json doit contenir:
 *   - data: les données extraites (header, lines)
 *   - confidence: le score de confiance (0-1)
 *
 * Output: objet JSON avec:
 *   - validation.is_valid: booléen
 *   - validation.errors: tableau des erreurs bloquantes
 *   - validation.warnings: tableau des avertissements
 *   - validation.nb_lines: nombre de lignes
 *   - validation.confidence_percent: confiance en %
 */

// Récupération des données
const data = $input.item.json.data;
const errors = [];
const warnings = [];

// ==========================================
// VALIDATION HEADER
// ==========================================

if (!data.header) {
  errors.push('Header manquant');
} else {
  const header = data.header;

  // Champs obligatoires
  if (!header.delivery_number) {
    errors.push('delivery_number manquant');
  } else if (header.delivery_number.length < 3) {
    warnings.push('delivery_number très court (< 3 caractères)');
  }

  if (!header.delivery_date) {
    errors.push('delivery_date manquante');
  } else {
    // Valider que c'est une date valide
    const deliveryDate = new Date(header.delivery_date);
    if (isNaN(deliveryDate.getTime())) {
      errors.push('delivery_date invalide (format non reconnu)');
    } else {
      // Vérifier que la date n'est pas dans le futur
      const today = new Date();
      today.setHours(0, 0, 0, 0);
      if (deliveryDate > today) {
        warnings.push('delivery_date dans le futur');
      }

      // Vérifier que la date n'est pas trop ancienne (> 1 an)
      const oneYearAgo = new Date();
      oneYearAgo.setFullYear(oneYearAgo.getFullYear() - 1);
      if (deliveryDate < oneYearAgo) {
        warnings.push('delivery_date très ancienne (> 1 an)');
      }
    }
  }

  // Champs optionnels mais recommandés
  if (!header.supplier_ref) {
    warnings.push('supplier_ref manquante (optionnel mais recommandé)');
  }

  if (!header.order_ref) {
    warnings.push('order_ref manquante (recommandé pour rapprochement)');
  }

  // Validation adresse de livraison
  if (header.delivery_address) {
    if (!header.delivery_address.street && !header.delivery_address.city) {
      warnings.push('Adresse de livraison incomplète');
    }
  }
}

// ==========================================
// VALIDATION LIGNES
// ==========================================

if (!data.lines || !Array.isArray(data.lines)) {
  errors.push('Lignes manquantes ou format invalide');
} else if (data.lines.length === 0) {
  errors.push('Aucune ligne extraite (BL vide)');
} else {
  // Validation de chaque ligne
  data.lines.forEach((line, idx) => {
    const lineNum = idx + 1;

    // Au moins une référence ou description
    if (!line.supplier_ref && !line.description) {
      errors.push(`Ligne ${lineNum}: supplier_ref et description manquants`);
    }

    // Quantité livrée obligatoire
    if (line.quantity_delivered === undefined || line.quantity_delivered === null) {
      errors.push(`Ligne ${lineNum}: quantity_delivered manquante`);
    } else {
      // Vérifier que c'est un nombre valide
      const qty = parseFloat(line.quantity_delivered);
      if (isNaN(qty)) {
        errors.push(`Ligne ${lineNum}: quantity_delivered invalide (non numérique)`);
      } else if (qty <= 0) {
        errors.push(`Ligne ${lineNum}: quantity_delivered doit être > 0 (reçu: ${qty})`);
      } else if (qty > 100000) {
        warnings.push(`Ligne ${lineNum}: quantity_delivered très élevée (${qty})`);
      }
    }

    // Validation prix unitaire si présent
    if (line.unit_price !== undefined && line.unit_price !== null) {
      const price = parseFloat(line.unit_price);
      if (isNaN(price)) {
        warnings.push(`Ligne ${lineNum}: unit_price invalide`);
      } else if (price < 0) {
        warnings.push(`Ligne ${lineNum}: unit_price négatif (${price}€)`);
      } else if (price === 0) {
        warnings.push(`Ligne ${lineNum}: unit_price à 0€`);
      }
    }

    // Validation total ligne si présent
    if (line.line_total_ht !== undefined && line.line_total_ht !== null) {
      const total = parseFloat(line.line_total_ht);
      if (isNaN(total)) {
        warnings.push(`Ligne ${lineNum}: line_total_ht invalide`);
      } else if (line.unit_price && line.quantity_delivered) {
        // Vérifier cohérence qty * prix = total
        const calculated = line.quantity_delivered * line.unit_price;
        const diff = Math.abs(calculated - total);
        if (diff > 0.02) {
          warnings.push(`Ligne ${lineNum}: incohérence total (${total}€ vs calculé ${calculated.toFixed(2)}€)`);
        }
      }
    }

    // Vérifier que la référence n'est pas trop courte
    if (line.supplier_ref && line.supplier_ref.length < 2) {
      warnings.push(`Ligne ${lineNum}: supplier_ref très courte`);
    }
  });

  // Vérifier qu'il n'y a pas trop de lignes (possible erreur d'extraction)
  if (data.lines.length > 500) {
    warnings.push(`Nombre de lignes très élevé (${data.lines.length}), vérifier l'extraction`);
  }
}

// ==========================================
// VALIDATION NIVEAU DE CONFIANCE
// ==========================================

const confidence = $input.item.json.confidence || 0;
const CONFIDENCE_THRESHOLD = 0.80;

if (confidence < CONFIDENCE_THRESHOLD) {
  warnings.push(`Confiance faible: ${(confidence * 100).toFixed(1)}% (seuil: ${(CONFIDENCE_THRESHOLD * 100).toFixed(0)}%)`);
}

if (confidence < 0.60) {
  errors.push('Confiance très faible (< 60%), extraction probablement incorrecte');
}

// ==========================================
// VALIDATION TOTAUX (si présents)
// ==========================================

if (data.totals) {
  const totals = data.totals;

  // Calculer la somme des lignes
  let calculated_total = 0;
  if (data.lines) {
    data.lines.forEach(line => {
      if (line.line_total_ht) {
        calculated_total += parseFloat(line.line_total_ht);
      }
    });
  }

  // Comparer avec le total déclaré
  if (totals.total_ht && calculated_total > 0) {
    const diff = Math.abs(calculated_total - totals.total_ht);
    if (diff > 0.10) {
      warnings.push(`Somme lignes (${calculated_total.toFixed(2)}€) ≠ total_ht (${totals.total_ht.toFixed(2)}€), écart: ${diff.toFixed(2)}€`);
    }
  }
}

// ==========================================
// CONSTRUCTION DU RÉSULTAT
// ==========================================

return {
  json: {
    // Conserver toutes les données originales
    ...$input.item.json,

    // Ajouter les résultats de validation
    validation: {
      is_valid: errors.length === 0,
      has_warnings: warnings.length > 0,
      errors: errors,
      warnings: warnings,
      nb_lines: data.lines ? data.lines.length : 0,
      confidence_percent: (confidence * 100).toFixed(1),
      validated_at: new Date().toISOString()
    }
  }
};
