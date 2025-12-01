/**
 * Validation des données de Facture
 *
 * Ce code peut être utilisé dans un node "Code" de n8n pour valider
 * les données extraites d'une facture.
 *
 * Input attendu: $input.item.json doit contenir:
 *   - data: les données extraites (header, lines, totals)
 *   - confidence: le score de confiance (0-1)
 *
 * Output: objet JSON avec:
 *   - validation.is_valid: booléen
 *   - validation.errors: tableau des erreurs bloquantes
 *   - validation.warnings: tableau des avertissements
 *   - validation.totals_verified: booléen (cohérence totaux)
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
  if (!header.invoice_number) {
    errors.push('invoice_number manquant');
  } else if (header.invoice_number.length < 3) {
    warnings.push('invoice_number très court (< 3 caractères)');
  }

  if (!header.invoice_date) {
    errors.push('invoice_date manquante');
  } else {
    const invoiceDate = new Date(header.invoice_date);
    if (isNaN(invoiceDate.getTime())) {
      errors.push('invoice_date invalide');
    } else {
      // Vérifier que la date n'est pas dans le futur
      const today = new Date();
      today.setHours(0, 0, 0, 0);
      if (invoiceDate > today) {
        errors.push('invoice_date dans le futur (invalide)');
      }

      // Vérifier que la date n'est pas trop ancienne
      const twoYearsAgo = new Date();
      twoYearsAgo.setFullYear(twoYearsAgo.getFullYear() - 2);
      if (invoiceDate < twoYearsAgo) {
        warnings.push('invoice_date très ancienne (> 2 ans)');
      }
    }
  }

  if (!header.due_date) {
    errors.push('due_date manquante');
  } else {
    const dueDate = new Date(header.due_date);
    if (isNaN(dueDate.getTime())) {
      errors.push('due_date invalide');
    } else if (header.invoice_date) {
      const invoiceDate = new Date(header.invoice_date);

      // Vérifier que due_date >= invoice_date
      if (dueDate < invoiceDate) {
        errors.push('due_date antérieure à invoice_date (invalide)');
      }

      // Vérifier un délai raisonnable (< 1 an)
      const daysDiff = Math.floor((dueDate - invoiceDate) / (1000 * 60 * 60 * 24));
      if (daysDiff > 365) {
        warnings.push(`Délai de paiement très long (${daysDiff} jours)`);
      }
    }
  }

  // Vérifier le numéro de BL associé (recommandé)
  if (!header.delivery_ref) {
    warnings.push('delivery_ref manquante (recommandé pour rapprochement BL)');
  }

  // Vérifier le numéro de commande (recommandé)
  if (!header.order_ref) {
    warnings.push('order_ref manquante (recommandé pour rapprochement commande)');
  }
}

// ==========================================
// VALIDATION TOTAUX (CRITIQUE POUR FACTURES)
// ==========================================

let totals_verified = false;

if (!data.totals) {
  errors.push('Totaux manquants (CRITIQUE pour une facture)');
} else {
  const totals = data.totals;

  // Vérifier présence des totaux obligatoires
  if (totals.total_ht === undefined || totals.total_ht === null) {
    errors.push('total_ht manquant');
  }
  if (totals.total_tva === undefined || totals.total_tva === null) {
    errors.push('total_tva manquant');
  }
  if (totals.total_ttc === undefined || totals.total_ttc === null) {
    errors.push('total_ttc manquant');
  }

  // Si tous les totaux sont présents, vérifier la cohérence
  if (totals.total_ht !== undefined && totals.total_tva !== undefined && totals.total_ttc !== undefined) {
    const ht = parseFloat(totals.total_ht);
    const tva = parseFloat(totals.total_tva);
    const ttc = parseFloat(totals.total_ttc);

    // Vérifier que ce sont des nombres valides
    if (isNaN(ht) || isNaN(tva) || isNaN(ttc)) {
      errors.push('Totaux invalides (non numériques)');
    } else {
      // Vérifier cohérence HT + TVA = TTC
      const calculated_ttc = ht + tva;
      const diff = Math.abs(calculated_ttc - ttc);

      if (diff > 0.02) {
        // Écart > 2 centimes = erreur
        errors.push(
          `Totaux incohérents: HT(${ht.toFixed(2)}) + TVA(${tva.toFixed(2)}) = ${calculated_ttc.toFixed(2)} ≠ TTC(${ttc.toFixed(2)}), écart: ${diff.toFixed(2)}€`
        );
      } else if (diff > 0.01) {
        // Écart 1-2 centimes = warning (arrondi)
        warnings.push(`Petit écart dans les totaux: ${diff.toFixed(2)}€ (probablement arrondi)`);
        totals_verified = true;
      } else {
        // Écart < 1 centime = OK
        totals_verified = true;
      }

      // Vérifier montants positifs
      if (ttc <= 0) {
        errors.push('total_ttc doit être strictement positif');
      }
      if (ht < 0) {
        errors.push('total_ht ne peut pas être négatif');
      }
      if (tva < 0) {
        warnings.push('total_tva négatif (avoir ?)');
      }

      // Vérifier cohérence TVA/HT (taux raisonnable)
      if (ht > 0) {
        const taux_tva = (tva / ht) * 100;
        if (taux_tva < 0 || taux_tva > 50) {
          warnings.push(`Taux TVA inhabituel: ${taux_tva.toFixed(2)}%`);
        }
      }
    }
  }
}

// ==========================================
// VALIDATION LIGNES
// ==========================================

if (!data.lines || !Array.isArray(data.lines)) {
  errors.push('Lignes manquantes ou format invalide');
} else if (data.lines.length === 0) {
  errors.push('Aucune ligne extraite (facture vide)');
} else {
  let sum_ht = 0;
  let has_line_totals = false;

  // Validation de chaque ligne
  data.lines.forEach((line, idx) => {
    const lineNum = idx + 1;

    // Description ou référence obligatoire
    if (!line.description && !line.supplier_ref) {
      errors.push(`Ligne ${lineNum}: description et supplier_ref manquants`);
    }

    // Quantité obligatoire
    if (line.quantity === undefined || line.quantity === null) {
      errors.push(`Ligne ${lineNum}: quantity manquante`);
    } else {
      const qty = parseFloat(line.quantity);
      if (isNaN(qty)) {
        errors.push(`Ligne ${lineNum}: quantity invalide`);
      } else if (qty <= 0) {
        errors.push(`Ligne ${lineNum}: quantity doit être > 0`);
      }
    }

    // Prix unitaire HT obligatoire pour facture
    if (line.unit_price_ht === undefined || line.unit_price_ht === null) {
      warnings.push(`Ligne ${lineNum}: unit_price_ht manquant`);
    } else {
      const price = parseFloat(line.unit_price_ht);
      if (isNaN(price)) {
        errors.push(`Ligne ${lineNum}: unit_price_ht invalide`);
      } else if (price < 0) {
        warnings.push(`Ligne ${lineNum}: unit_price_ht négatif (avoir ?)`);
      }
    }

    // Total ligne
    if (line.line_total_ht !== undefined && line.line_total_ht !== null) {
      const total = parseFloat(line.line_total_ht);
      has_line_totals = true;

      if (!isNaN(total)) {
        sum_ht += total;

        // Vérifier cohérence avec qty * prix
        if (line.unit_price_ht !== undefined && line.quantity !== undefined) {
          const calculated = line.quantity * line.unit_price_ht;
          const diff = Math.abs(calculated - total);
          if (diff > 0.02) {
            warnings.push(
              `Ligne ${lineNum}: incohérence total (${total.toFixed(2)}€ vs calculé ${calculated.toFixed(2)}€)`
            );
          }
        }
      }
    }

    // TVA ligne
    if (line.vat_rate !== undefined) {
      const vat = parseFloat(line.vat_rate);
      if (!isNaN(vat)) {
        if (vat < 0 || vat > 50) {
          warnings.push(`Ligne ${lineNum}: taux TVA inhabituel (${vat}%)`);
        }
      }
    }
  });

  // Vérifier que la somme des lignes correspond au total HT
  if (has_line_totals && data.totals && data.totals.total_ht) {
    const diff = Math.abs(sum_ht - data.totals.total_ht);
    if (diff > 0.10) {
      warnings.push(
        `Somme lignes HT (${sum_ht.toFixed(2)}€) ≠ total_ht (${data.totals.total_ht.toFixed(2)}€), écart: ${diff.toFixed(2)}€`
      );
    }
  }

  // Vérifier nombre de lignes raisonnable
  if (data.lines.length > 1000) {
    warnings.push(`Nombre de lignes très élevé (${data.lines.length})`);
  }
}

// ==========================================
// VALIDATION NIVEAU DE CONFIANCE
// ==========================================

const confidence = $input.item.json.confidence || 0;
const CONFIDENCE_THRESHOLD = 0.90; // Plus strict pour les factures

if (confidence < CONFIDENCE_THRESHOLD) {
  warnings.push(
    `Confiance en-dessous du seuil: ${(confidence * 100).toFixed(1)}% (seuil: ${(CONFIDENCE_THRESHOLD * 100).toFixed(0)}%)`
  );
}

if (confidence < 0.75) {
  errors.push('Confiance très faible (< 75%), extraction probablement incorrecte');
}

// ==========================================
// VALIDATION PAIEMENT (si présent)
// ==========================================

if (data.payment) {
  if (data.payment.payment_terms) {
    // Vérifier que les conditions de paiement sont cohérentes avec due_date
    const terms = data.payment.payment_terms.toLowerCase();
    if (terms.includes('comptant') || terms.includes('immediate')) {
      if (data.header && data.header.invoice_date && data.header.due_date) {
        const invoiceDate = new Date(data.header.invoice_date);
        const dueDate = new Date(data.header.due_date);
        const daysDiff = Math.floor((dueDate - invoiceDate) / (1000 * 60 * 60 * 24));

        if (daysDiff > 7) {
          warnings.push(`Paiement "comptant" mais échéance à ${daysDiff} jours`);
        }
      }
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
      totals_verified: totals_verified && errors.length === 0,
      validated_at: new Date().toISOString()
    }
  }
};
