/**
 * n8n Code Node - Prepare Attachment Data
 *
 * Purpose: Prepare attachment metadata for database insertion
 * Input: Single attachment object from loop
 * Output: Attachment data ready for DB insert
 *
 * Multi-item processing: NO (called in loop)
 */

const attachment = $json;

// Récupérer l'email_id depuis le node d'insertion email
const emailData = $('PostgreSQL - Insert Email Messages').item.json;
const emailId = emailData.email_id;

// Récupérer aussi le message_id pour créer le path
const messageId = emailData.message_id || 'unknown';

/**
 * Classify attachment type based on filename
 */
function classifyAttachmentType(filename) {
  const lower = (filename || '').toLowerCase();

  if (/facture|invoice/i.test(lower)) return 'INVOICE';
  if (/livraison|delivery|bl/i.test(lower)) return 'DELIVERY_NOTE';
  if (/commande|order|confirmation/i.test(lower)) return 'ORDER_CONFIRMATION';
  if (/avoir|credit.*note/i.test(lower)) return 'CREDIT_NOTE';
  if (/\.pdf$/i.test(lower)) return 'PDF_UNKNOWN';
  if (/\.xlsx?$/i.test(lower)) return 'EXCEL';
  if (/\.(jpg|jpeg|png|gif)$/i.test(lower)) return 'IMAGE';

  return 'OTHER';
}

/**
 * Generate safe filename (sanitize)
 */
function sanitizeFilename(filename) {
  return filename
    .replace(/[^a-zA-Z0-9._-]/g, '_')
    .replace(/_{2,}/g, '_');
}

// Préparer les données de la pièce jointe
const filename = attachment.filename || attachment.name || 'unknown';
const safeFilename = sanitizeFilename(filename);
const contentType = attachment.contentType ||
                    attachment.mimeType ||
                    attachment.type ||
                    'application/octet-stream';

// Calculer taille en KB
let fileSizeKb = null;
if (attachment.size) {
  fileSizeKb = Math.round(attachment.size / 1024);
} else if (attachment.fileSize) {
  fileSizeKb = Math.round(attachment.fileSize / 1024);
}

// Construire le storage path
// Format: /mnt/user-data/uploads/email_attachments/{email_id}/{filename}
const storagePath = `/mnt/user-data/uploads/email_attachments/${emailId}/${safeFilename}`;

// Classification du document
const documentType = classifyAttachmentType(filename);

return {
  json: {
    email_id: emailId,
    filename: filename,
    content_type: contentType,
    file_size_kb: fileSizeKb,
    storage_path: storagePath,
    document_type: documentType,
    processing_status: 'PENDING',
    created_at: new Date().toISOString()
  },
  binary: {
    data: attachment.data || $binary.data
  }
};
