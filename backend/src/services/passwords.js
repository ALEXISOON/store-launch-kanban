'use strict';

const bcrypt = require('bcryptjs');

/**
 * Hash y verificación de contraseñas con bcrypt.
 * Los hashes existentes (coste 10) siguen verificándose aunque se suba BCRYPT_ROUNDS.
 * @param {{rounds: number}} opts
 */
function createPasswordService({ rounds }) {
  let dummyHash;

  return {
    hash(plain) {
      return bcrypt.hash(plain, rounds);
    },

    /**
     * Compara en tiempo comparable aunque el usuario no exista (evita enumerar correos por tiempos).
     * @param {string} plain
     * @param {string|null|undefined} hash
     */
    async verify(plain, hash) {
      if (!hash) {
        dummyHash = dummyHash || (await bcrypt.hash('dummy-password-for-timing', rounds));
        await bcrypt.compare(plain, dummyHash);
        return false;
      }
      return bcrypt.compare(plain, hash);
    },
  };
}

module.exports = { createPasswordService };
