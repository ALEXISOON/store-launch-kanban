'use strict';

const multer = require('multer');

/**
 * Subida de un único archivo en memoria con límites estrictos.
 * El contenido real se valida después con `inspectUpload` (firma de archivo + extensión).
 */
function createUpload({ maxBytes }) {
  return multer({
    storage: multer.memoryStorage(),
    limits: {
      fileSize: maxBytes,
      files: 1,
      fields: 20,
      fieldSize: 64 * 1024,
      parts: 30,
    },
  });
}

module.exports = { createUpload };
