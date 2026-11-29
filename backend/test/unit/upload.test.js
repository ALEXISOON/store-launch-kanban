'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const {
  inspectUpload,
  sniffKind,
  sanitizeFilename,
  fixFilenameEncoding,
} = require('../../src/validation/upload');

const pad = (...bytes) => Buffer.concat([Buffer.from(bytes), Buffer.alloc(16)]);
const PDF = Buffer.from('%PDF-1.7\n....');
const PNG = pad(0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a);
const JPG = pad(0xff, 0xd8, 0xff, 0xe0);
const ZIP = pad(0x50, 0x4b, 0x03, 0x04);
const OLE = pad(0xd0, 0xcf, 0x11, 0xe0, 0xa1, 0xb1, 0x1a, 0xe1);

test('reconoce formatos por firma', () => {
  assert.equal(sniffKind(PDF), 'pdf');
  assert.equal(sniffKind(PNG), 'png');
  assert.equal(sniffKind(JPG), 'jpg');
  assert.equal(sniffKind(ZIP), 'zip');
  assert.equal(sniffKind(OLE), 'ole');
  assert.equal(sniffKind(Buffer.from('<html><script>alert(1)</script>')), null);
  assert.equal(sniffKind(Buffer.alloc(3)), null);
});

test('acepta archivos coherentes y devuelve MIME derivado de la extensión', () => {
  assert.deepEqual(inspectUpload(PDF, 'plano.PDF'), {
    ok: true,
    mime: 'application/pdf',
    filename: 'plano.PDF',
  });
  assert.equal(inspectUpload(JPG, 'foto.jpeg').mime, 'image/jpeg');
  assert.match(inspectUpload(ZIP, 'a.docx').mime, /wordprocessingml/);
  assert.match(inspectUpload(ZIP, 'a.xlsx').mime, /spreadsheetml/);
  assert.equal(inspectUpload(OLE, 'a.doc').mime, 'application/msword');
  assert.equal(inspectUpload(OLE, 'a.xls').mime, 'application/vnd.ms-excel');
});

test('rechaza extensiones no permitidas y contenido que no coincide', () => {
  assert.equal(inspectUpload(PDF, 'virus.exe').ok, false);
  assert.equal(inspectUpload(PDF, 'sin_extension').ok, false);
  assert.equal(inspectUpload(Buffer.from('<html></html>......'), 'falso.pdf').ok, false); // HTML disfrazado
  assert.equal(inspectUpload(PNG, 'imagen.pdf').ok, false); // PNG con extensión pdf
  assert.equal(inspectUpload(ZIP, 'macro.xls').ok, false);
});

test('sanea nombres: sin rutas ni caracteres de control o de cabecera', () => {
  assert.equal(sanitizeFilename('../../etc/passwd'), 'passwd');
  assert.equal(sanitizeFilename('C:\\temp\\a.pdf'), 'a.pdf');
  assert.equal(
    sanitizeFilename('a"\r\nSet-Cookie: x.pdf'),
    'a"__Set-Cookie_ x.pdf'.replace('"', '_'),
  );
  assert.equal(sanitizeFilename(''), 'documento');
  assert.ok(sanitizeFilename('x'.repeat(500) + '.pdf').length <= 200);
});

test('repara nombres UTF-8 decodificados como latin1 por multer', () => {
  const mojibake = Buffer.from('Presupuesto_año.pdf', 'utf8').toString('latin1');
  assert.equal(fixFilenameEncoding(mojibake), 'Presupuesto_año.pdf');
  assert.equal(fixFilenameEncoding('plano.pdf'), 'plano.pdf');
  assert.equal(fixFilenameEncoding('日本語.pdf'), '日本語.pdf');
  assert.equal(inspectUpload(PDF, mojibake).filename, 'Presupuesto_año.pdf');
});
