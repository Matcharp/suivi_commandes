/**
 * n8n Code Node - Email Classification
 *
 * Purpose: Classify email type and extract document numbers
 * Input: Normalized email data
 * Output: Email data with type, confidence score, and extracted numbers
 *
 * Multi-item processing: YES
 */

const items = $input.all();
const results = [];

/**
 * Classify email type based on subject, body, and attachments
 */
function classifyEmailType(subject, body, attachments) {
  const subjectLower = (subject || '').toLowerCase();
  const bodyLower = (body || '').toLowerCase();
  const combined = subjectLower + ' ' + bodyLower;

  // Patterns de classification par type
  const patterns = {
    ORDER_CONFIRMATION: [
      /confirmation.*commande/i,
      /commande.*confirmée/i,
      /order.*confirmation/i,
      /votre.*commande.*enregistrée/i
    ],
    DELIVERY_NOTIFICATION: [
      /expédition/i,
      /livraison/i,
      /delivery/i,
      /bon.*livraison/i,
      /bl.*n°/i,
      /shipped/i,
      /en.*cours.*livraison/i
    ],
    INVOICE: [
      /facture/i,
      /invoice/i,
      /facture.*acquittée/i,
      /billing/i,
      /payment.*due/i
    ],
    CREDIT_NOTE: [
      /avoir/i,
      /credit.*note/i,
      /remboursement/i,
      /refund/i
    ]
  };

  // Tester chaque pattern
  for (const [type, regexList] of Object.entries(patterns)) {
    for (const regex of regexList) {
      if (regex.test(combined)) {
        return type;
      }
    }
  }

  // Classifier aussi basé sur les pièces jointes
  if (attachments && attachments.length > 0) {
    const filenames = attachments
      .map(a => (a.filename || '').toLowerCase())
      .join(' ');

    if (/facture|invoice/i.test(filenames)) return 'INVOICE';
    if (/livraison|delivery|bl/i.test(filenames)) return 'DELIVERY_NOTIFICATION';
    if (/commande|order.*confirmation/i.test(filenames)) return 'ORDER_CONFIRMATION';
  }

  return 'OTHER';
}

/**
 * Extract document reference numbers from text
 */
function extractDocumentNumbers(text) {
  const numbers = {
    order_ref: null,
    delivery_number: null,
    invoice_number: null
  };

  // Patterns pour numéro de commande
  const orderPatterns = [
    /commande\s*(?:n°|n|numero|number)?\s*:?\s*([A-Z0-9-]+)/i,
    /order\s*(?:n°|n|#|number)?\s*:?\s*([A-Z0-9-]+)/i,
    /référence\s*(?:commande)?\s*:?\s*([A-Z0-9-]+)/i
  ];

  for (const pattern of orderPatterns) {
    const match = text.match(pattern);
    if (match) {
      numbers.order_ref = match[1];
      break;
    }
  }

  // Patterns pour BL
  const deliveryPatterns = [
    /bl\s*(?:n°|n|numero)?\s*:?\s*([A-Z0-9-]+)/i,
    /bon.*livraison\s*(?:n°|n)?\s*:?\s*([A-Z0-9-]+)/i,
    /delivery.*(?:note|number)\s*:?\s*([A-Z0-9-]+)/i
  ];

  for (const pattern of deliveryPatterns) {
    const match = text.match(pattern);
    if (match) {
      numbers.delivery_number = match[1];
      break;
    }
  }

  // Patterns pour facture
  const invoicePatterns = [
    /facture\s*(?:acquittée\s*)?(?:n°|n|numero)?\s*:?\s*([A-Z0-9-]+)/i,
    /invoice\s*(?:n°|n|#|number)?\s*:?\s*([A-Z0-9-]+)/i
  ];

  for (const pattern of invoicePatterns) {
    const match = text.match(pattern);
    if (match) {
      numbers.invoice_number = match[1];
      break;
    }
  }

  return numbers;
}

/**
 * Calculate confidence score based on classification
 */
function calculateConfidence(emailType, extractedNumbers) {
  if (emailType === 'OTHER') return 0.5;

  // Plus de confiance si on a extrait des numéros de document
  let score = 0.75;

  if (emailType === 'ORDER_CONFIRMATION' && extractedNumbers.order_ref) {
    score = 0.95;
  } else if (emailType === 'DELIVERY_NOTIFICATION' && extractedNumbers.delivery_number) {
    score = 0.95;
  } else if (emailType === 'INVOICE' && extractedNumbers.invoice_number) {
    score = 0.95;
  }

  return score;
}

// Traiter chaque item
for (const item of items) {
  const data = item.json;
  const fullText = (data.subject || '') + ' ' + (data.body_text || '');

  // Classification
  const emailType = classifyEmailType(
    data.subject,
    data.body_text,
    data.attachments
  );

  // Extraction des numéros
  const documentNumbers = extractDocumentNumbers(fullText);

  // Score de confiance
  const confidenceScore = calculateConfidence(emailType, documentNumbers);

  // Ajouter les données de classification
  results.push({
    json: {
      ...data,
      email_type: emailType,
      confidence_score: confidenceScore,
      extracted_numbers: documentNumbers
    }
  });
}

return results;
