/**
 * n8n Code Node - Extract Email Metadata
 *
 * Purpose: Extract and normalize metadata from Gmail messages
 * Input: Raw Gmail message objects
 * Output: Normalized email data with attachments info
 *
 * Multi-item processing: YES
 */

// Traiter TOUS les items
const items = $input.all();
const results = [];

// Fonction extraction email depuis objet Gmail
function extractEmailFromGmailObject(emailObj) {
  if (typeof emailObj === 'string') {
    return extractEmailFromString(emailObj);
  }
  if (emailObj && typeof emailObj === 'object') {
    if (emailObj.value) return extractEmailFromString(emailObj.value);
    if (emailObj.address) return emailObj.address.trim().toLowerCase();
  }
  return '';
}

function extractEmailFromString(str) {
  if (!str) return '';
  const emailStr = String(str);

  // Format: "Name <email@domain.com>"
  const bracketMatch = emailStr.match(/<([^<>]+@[^<>]+)>/);
  if (bracketMatch) return bracketMatch[1].trim().toLowerCase();

  // Format: email@domain.com
  const emailMatch = emailStr.match(/([a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,})/);
  if (emailMatch) return emailMatch[1].trim().toLowerCase();

  // Fallback
  if (emailStr.includes('@')) return emailStr.trim().toLowerCase();
  return '';
}

function extractNameFromGmailObject(emailObj) {
  if (emailObj && typeof emailObj === 'object' && emailObj.name) {
    return emailObj.name.trim();
  }
  if (emailObj && typeof emailObj === 'object' && emailObj.value) {
    const nameMatch = emailObj.value.match(/^"?([^"<]+?)"?\s*</);
    if (nameMatch) return nameMatch[1].trim();
  }
  if (typeof emailObj === 'string') {
    const nameMatch = emailObj.match(/^"?([^"<]+?)"?\s*</);
    if (nameMatch) return nameMatch[1].trim();
  }
  return '';
}

function extractTextFromHtml(html) {
  if (!html) return '';

  let text = html
    // Retirer styles et scripts
    .replace(/<style[^>]*>.*?<\/style>/gis, '')
    .replace(/<script[^>]*>.*?<\/script>/gis, '')

    // Convertir certains tags en newlines
    .replace(/<br\s*\/?>/gi, '\n')
    .replace(/<\/p>/gi, '\n')
    .replace(/<\/div>/gi, '\n')

    // Retirer tous les autres tags
    .replace(/<[^>]+>/g, ' ')

    // Décoder entités HTML communes
    .replace(/&nbsp;/g, ' ')
    .replace(/&eacute;/g, 'é')
    .replace(/&egrave;/g, 'è')
    .replace(/&agrave;/g, 'à')
    .replace(/&ccedil;/g, 'ç')
    .replace(/&ecirc;/g, 'ê')
    .replace(/&icirc;/g, 'î')
    .replace(/&ocirc;/g, 'ô')
    .replace(/&ucirc;/g, 'û')
    .replace(/&deg;/g, '°')
    .replace(/&euro;/g, '€')
    .replace(/&quot;/g, '"')
    .replace(/&apos;/g, "'")
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&amp;/g, '&')

    // Nettoyer les espaces
    .replace(/\s+/g, ' ')
    .trim();

  return text;
}

// Traitement de chaque email
for (const item of items) {
  const data = item.json;

  // Extraire le texte du body (plain text ou depuis HTML)
  const bodyText = data.text ||
                   data.textPlain ||
                   extractTextFromHtml(data.html || data.textHtml) ||
                   '';

  const bodyHtml = data.html || data.textHtml || '';

  // Construire l'objet email normalisé
  const emailData = {
    message_id: data.id || data.messageId || '',
    thread_id: data.threadId || '',
    sender_email: extractEmailFromGmailObject(data.from),
    sender_name: extractNameFromGmailObject(data.from),
    recipient_email: extractEmailFromGmailObject(data.to),
    subject: data.subject || '',
    body_text: bodyText,
    body_html: bodyHtml,
    sent_at: data.date || new Date().toISOString(),
    received_at: new Date().toISOString(),
    received_date: null,
    nb_attachments: 0,
    has_attachments: false,
    attachments: []
  };

  // Extraire date au format YYYY-MM-DD
  try {
    const dateObj = new Date(emailData.sent_at);
    emailData.received_date = dateObj.toISOString().split('T')[0];
  } catch (e) {
    emailData.received_date = new Date().toISOString().split('T')[0];
  }

  // Gérer les pièces jointes
  if (data.attachments && Array.isArray(data.attachments) && data.attachments.length > 0) {
    emailData.nb_attachments = data.attachments.length;
    emailData.has_attachments = true;
    emailData.attachments = data.attachments;
  }

  results.push({ json: emailData });
}

return results;
