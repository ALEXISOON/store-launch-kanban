'use strict';

/**
 * Inspección de archivos adjuntos por contenido (firma "magic bytes") y extensión.
 * No se confía en el Content-Type que declara el cliente.
 */

const path = require('node:path');

const MIME_BY_EXT = Object.freeze({
  '.pdf': 'application/pdf',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.doc': 'application/msword',
  '.docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  '.xls': 'application/vnd.ms-excel',
  '.xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
});

const KIND_EXTENSIONS = Object.freeze({
  pdf: ['.pdf'],
  png: ['.png'],
  jpg: ['.jpg', '.jpeg'],
  zip: ['.docx', '.xlsx'], // Office Open XML son contenedores ZIP
  ole: ['.doc', '.xls'], // Office 97-2003 (OLE2)
});

const ALLOWED_DESCRIPTION = 'PDF, Word (.doc/.docx), Excel (.xls/.xlsx), JPG o PNG';

function sniffKind(buf) {
  if (!Buffer.isBuffer(buf) || buf.length < 8) return null;
  if (buf.subarray(0, 5).toString('latin1') === '%PDF-') return 'pdf';
  if (buf.subarray(0, 8).equals(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a])))
    return 'png';
  if (buf[0] === 0xff && buf[1] === 0xd8 && buf[2] === 0xff) return 'jpg';
  if (
    buf[0] === 0x50 &&
    buf[1] === 0x4b &&
    (buf[2] === 0x03 || buf[2] === 0x05) &&
    (buf[3] === 0x04 || buf[3] === 0x06)
  ) {
    return 'zip';
  }
  if (buf.subarray(0, 8).equals(Buffer.from([0xd0, 0xcf, 0x11, 0xe0, 0xa1, 0xb1, 0x1a, 0xe1])))
    return 'ole';
  return null;
}

/**
 * multer (1.x/2.x) decodifica el nombre como latin1; recuperamos el UTF-8 original.
 * @param {string} name
 */
function fixFilenameEncoding(name) {
  if (typeof name !== 'string') return '';
  // Si ya contiene caracteres fuera de latin1 (> 0xFF) no hay nada que reparar.
  for (let i = 0; i < name.length; i += 1) {
    if (name.charCodeAt(i) > 0xff) return name;
  }
  const decoded = Buffer.from(name, 'latin1').toString('utf8');
  return decoded.includes(String.fromCharCode(0xfffd)) ? name : decoded;
}

/** Nombre seguro para almacenar/mostrar: sin rutas, sin caracteres de control, longitud acotada. */
function sanitizeFilename(name) {
  const base = path.basename(String(name || '').replace(/\\/g, '/'));
  // eslint-disable-next-line no-control-regex
  const clean = base.replace(/[\u0000-\u001f\u007f"<>|:*?]/g, '_').trim();
  const out = clean.length > 200 ? clean.slice(-200) : clean;
  return out || 'documento';
}

/**
 * @param {Buffer} buffer
 * @param {string} originalName
 * @returns {{ok: true, mime: string, filename: string} | {ok: false, reason: string}}
 */
function inspectUpload(buffer, originalName) {
  const filename = sanitizeFilename(fixFilenameEncoding(originalName));
  const ext = path.extname(filename).toLowerCase();
  if (!MIME_BY_EXT[ext]) {
    return {
      ok: false,
      reason: `Tipo de archivo no permitido. Formatos aceptados: ${ALLOWED_DESCRIPTION}`,
    };
  }
  const kind = sniffKind(buffer);
  if (!kind || !KIND_EXTENSIONS[kind].includes(ext)) {
    return {
      ok: false,
      reason: `El contenido del archivo no coincide con su extensión. Formatos aceptados: ${ALLOWED_DESCRIPTION}`,
    };
  }
  return { ok: true, mime: MIME_BY_EXT[ext], filename };
}

module.exports = {
  inspectUpload,
  sniffKind,
  sanitizeFilename,
  fixFilenameEncoding,
  ALLOWED_DESCRIPTION,
};
