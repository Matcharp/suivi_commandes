/**
 * n8n Code Node - Validate Extraction Results
 *
 * Purpose: Validate extracted data from PDF processing
 * Input: Extracted data from Python script
 * Output: Validated data with quality scores
 *
 * Multi-item processing: YES
 */

const items = $input.all();
const results = [];

/**
 * Validate required fields are present
 */
function validateRequiredFields(data, requiredFields) {
  const missing = [];

  for (const field of requiredFields) {
    if (!data[field] || data[field] === null || data[field] === '') {
      missing.push(field);
    }
  }

  return {
    isValid: missing.length === 0,
    missingFields: missing
  };
}

/**
 * Calculate data quality score (0-100)
 */
function calculateQualityScore(data, requiredFields, optionalFields) {
  let score = 0;
  const totalFields = requiredFields.length + optionalFields.length;

  // Required fields worth 70% of score
  const requiredScore = (requiredFields.length - data.validation.missingFields.length) / requiredFields.length * 70;

  // Optional fields worth 30% of score
  let optionalPresent = 0;
  for (const field of optionalFields) {
    if (data[field] && data[field] !== null && data[field] !== '') {
      optionalPresent++;
    }
  }
  const optionalScore = (optionalPresent / optionalFields.length) * 30;

  score = Math.round(requiredScore + optionalScore);

  return score;
}

/**
 * Validate delivery note data
 */
function validateDeliveryNote(data) {
  const required = ['delivery_number', 'order_ref', 'supplier_name'];
  const optional = ['delivery_date', 'total_amount', 'items'];

  const validation = validateRequiredFields(data, required);
  data.validation = validation;

  const qualityScore = calculateQualityScore(data, required, optional);
  data.quality_score = qualityScore;

  return data;
}

/**
 * Validate invoice data
 */
function validateInvoice(data) {
  const required = ['invoice_number', 'order_ref', 'supplier_name', 'total_amount_ttc'];
  const optional = ['invoice_date', 'due_date', 'payment_method', 'items'];

  const validation = validateRequiredFields(data, required);
  data.validation = validation;

  const qualityScore = calculateQualityScore(data, required, optional);
  data.quality_score = qualityScore;

  return data;
}

// Process each item
for (const item of items) {
  const data = item.json;

  // Déterminer le type de document
  const docType = data.document_type || data.type;

  let validatedData;
  if (docType === 'DELIVERY_NOTE' || docType === 'BL') {
    validatedData = validateDeliveryNote(data);
  } else if (docType === 'INVOICE' || docType === 'FACTURE') {
    validatedData = validateInvoice(data);
  } else {
    // Generic validation
    validatedData = {
      ...data,
      validation: { isValid: false, missingFields: ['unknown_type'] },
      quality_score: 0
    };
  }

  results.push({ json: validatedData });
}

return results;
