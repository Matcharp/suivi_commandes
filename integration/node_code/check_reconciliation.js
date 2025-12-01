/**
 * Vérification de rapprochement
 *
 * Ce code peut être utilisé dans un node "Code" de n8n pour effectuer
 * des vérifications de rapprochement entre commandes, BL et factures.
 *
 * Input attendu: dépend du type de rapprochement
 *   - Pour Commande vs BL: données de commande et de livraison
 *   - Pour BL vs Facture: données de BL et de facture
 *
 * Output: rapport de rapprochement avec écarts identifiés
 */

// ==========================================
// FONCTION: Rapprochement Commande vs BL
// ==========================================

function reconcileOrderDelivery(orderLines, deliveryLines) {
  const gaps = [];
  const matched = [];

  // Créer une map des lignes de livraison par référence
  const deliveryMap = new Map();
  deliveryLines.forEach(line => {
    const key = line.supplier_ref || line.description;
    if (!deliveryMap.has(key)) {
      deliveryMap.set(key, []);
    }
    deliveryMap.get(key).push(line);
  });

  // Comparer chaque ligne de commande
  orderLines.forEach(orderLine => {
    const key = orderLine.supplier_ref || orderLine.description;
    const deliveryMatches = deliveryMap.get(key) || [];

    let totalDelivered = 0;
    deliveryMatches.forEach(dl => {
      totalDelivered += dl.quantity_delivered || 0;
    });

    const qtyOrdered = orderLine.quantity || 0;
    const gap = qtyOrdered - totalDelivered;

    if (Math.abs(gap) > 0.01) {
      gaps.push({
        supplier_ref: orderLine.supplier_ref,
        description: orderLine.description,
        qty_ordered: qtyOrdered,
        qty_delivered: totalDelivered,
        gap_quantity: gap,
        gap_percentage: qtyOrdered > 0 ? (gap / qtyOrdered * 100) : 0,
        gap_value: gap * (orderLine.unit_price || 0)
      });
    } else {
      matched.push({
        supplier_ref: orderLine.supplier_ref,
        quantity: qtyOrdered
      });
    }
  });

  return {
    total_lines_checked: orderLines.length,
    lines_matched: matched.length,
    lines_with_gaps: gaps.length,
    gaps: gaps,
    status: gaps.length === 0 ? 'OK' : 'GAPS_FOUND'
  };
}

// ==========================================
// FONCTION: Rapprochement BL vs Facture
// ==========================================

function reconcileDeliveryInvoice(deliveryLines, invoiceLines) {
  const gaps = [];
  const matched = [];

  // Créer une map des lignes de facture par référence
  const invoiceMap = new Map();
  invoiceLines.forEach(line => {
    const key = line.supplier_ref || line.description;
    if (!invoiceMap.has(key)) {
      invoiceMap.set(key, []);
    }
    invoiceMap.get(key).push(line);
  });

  // Comparer chaque ligne de BL
  deliveryLines.forEach(deliveryLine => {
    const key = deliveryLine.supplier_ref || deliveryLine.description;
    const invoiceMatches = invoiceMap.get(key) || [];

    let totalInvoiced = 0;
    let totalInvoiceValue = 0;

    invoiceMatches.forEach(inv => {
      const qty = inv.quantity || 0;
      totalInvoiced += qty;
      totalInvoiceValue += (inv.line_total_ht || 0);
    });

    const qtyDelivered = deliveryLine.quantity_delivered || 0;
    const gap = qtyDelivered - totalInvoiced;

    const deliveryValue = qtyDelivered * (deliveryLine.unit_price || 0);
    const gapValue = deliveryValue - totalInvoiceValue;

    if (Math.abs(gap) > 0.01) {
      gaps.push({
        supplier_ref: deliveryLine.supplier_ref,
        description: deliveryLine.description,
        qty_delivered: qtyDelivered,
        qty_invoiced: totalInvoiced,
        gap_quantity: gap,
        gap_value: gapValue,
        delivery_value: deliveryValue,
        invoice_value: totalInvoiceValue
      });
    } else {
      matched.push({
        supplier_ref: deliveryLine.supplier_ref,
        quantity: qtyDelivered,
        value: deliveryValue
      });
    }
  });

  return {
    total_lines_checked: deliveryLines.length,
    lines_matched: matched.length,
    lines_with_gaps: gaps.length,
    gaps: gaps,
    status: gaps.length === 0 ? 'OK' : 'GAPS_FOUND'
  };
}

// ==========================================
// FONCTION: Formater rapport d'écarts
// ==========================================

function formatGapReport(reconciliation, type) {
  if (reconciliation.status === 'OK') {
    return {
      summary: `✅ Tous les articles concordent (${reconciliation.lines_matched} lignes)`,
      has_gaps: false
    };
  }

  const lines = [];
  lines.push(`⚠️ ${reconciliation.lines_with_gaps} article(s) avec écarts`);
  lines.push(`✅ ${reconciliation.lines_matched} article(s) concordent`);
  lines.push('');
  lines.push('Détail des écarts:');

  reconciliation.gaps.forEach((gap, idx) => {
    lines.push(`\n${idx + 1}. ${gap.supplier_ref || gap.description}`);

    if (type === 'ORDER_DELIVERY') {
      lines.push(`   Commandé: ${gap.qty_ordered}`);
      lines.push(`   Livré: ${gap.qty_delivered}`);
      lines.push(`   Écart: ${gap.gap_quantity} (${gap.gap_percentage.toFixed(1)}%)`);
      if (gap.gap_value) {
        lines.push(`   Valeur écart: ${gap.gap_value.toFixed(2)}€`);
      }
    } else if (type === 'DELIVERY_INVOICE') {
      lines.push(`   Livré: ${gap.qty_delivered}`);
      lines.push(`   Facturé: ${gap.qty_invoiced}`);
      lines.push(`   Écart quantité: ${gap.gap_quantity}`);
      if (gap.gap_value) {
        lines.push(`   Écart valeur: ${gap.gap_value.toFixed(2)}€`);
      }
    }
  });

  return {
    summary: lines.join('\n'),
    has_gaps: true,
    gap_details: reconciliation.gaps
  };
}

// ==========================================
// EXEMPLE D'UTILISATION DANS N8N
// ==========================================

// Pour utiliser ce code dans n8n, adaptez selon votre contexte:

/*
// Exemple 1: Rapprochement Commande vs BL
const orderData = $('Get Order Data').item.json;
const deliveryData = $input.item.json;

const reconciliation = reconcileOrderDelivery(
  orderData.lines,
  deliveryData.lines
);

const report = formatGapReport(reconciliation, 'ORDER_DELIVERY');

return {
  json: {
    reconciliation: reconciliation,
    report: report,
    has_gaps: report.has_gaps
  }
};
*/

/*
// Exemple 2: Rapprochement BL vs Facture
const deliveryData = $('Get Delivery Data').item.json;
const invoiceData = $input.item.json;

const reconciliation = reconcileDeliveryInvoice(
  deliveryData.lines,
  invoiceData.lines
);

const report = formatGapReport(reconciliation, 'DELIVERY_INVOICE');

return {
  json: {
    reconciliation: reconciliation,
    report: report,
    has_gaps: report.has_gaps,
    total_gap_value: reconciliation.gaps.reduce((sum, gap) => sum + (gap.gap_value || 0), 0)
  }
};
*/

// ==========================================
// CODE D'EXPORT POUR N8N
// ==========================================

// Par défaut, retourner les fonctions disponibles
return {
  json: {
    functions: {
      reconcileOrderDelivery: 'Disponible',
      reconcileDeliveryInvoice: 'Disponible',
      formatGapReport: 'Disponible'
    },
    usage: 'Copiez les fonctions nécessaires et adaptez selon votre contexte n8n',
    examples: 'Voir commentaires dans le code source'
  }
};
