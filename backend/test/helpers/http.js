'use strict';

/** Dobles mínimos de req/res de Express para probar middlewares sin levantar un servidor. */
function fakeReq({
  headers = {},
  ip = '127.0.0.1',
  method = 'GET',
  originalUrl = '/',
  path = '/',
  user,
  body,
} = {}) {
  const lower = Object.fromEntries(Object.entries(headers).map(([k, v]) => [k.toLowerCase(), v]));
  return {
    method,
    ip,
    originalUrl,
    path,
    user,
    body,
    get: (name) => lower[name.toLowerCase()],
  };
}

function fakeRes() {
  const res = {
    statusCode: 200,
    headers: {},
    body: undefined,
    headersSent: false,
    listeners: {},
    set(nameOrObj, value) {
      if (typeof nameOrObj === 'object') {
        for (const [k, v] of Object.entries(nameOrObj)) res.headers[k.toLowerCase()] = v;
      } else {
        res.headers[nameOrObj.toLowerCase()] = value;
      }
      return res;
    },
    status(code) {
      res.statusCode = code;
      return res;
    },
    json(payload) {
      res.body = payload;
      res.headersSent = true;
      return res;
    },
    on(evt, fn) {
      res.listeners[evt] = fn;
      return res;
    },
  };
  return res;
}

/** Ejecuta un middleware y devuelve el argumento con el que llamó a next() (undefined = continuó). */
function run(middleware, req, res = fakeRes()) {
  return new Promise((resolve) => {
    const next = (arg) => resolve({ nextArg: arg, res });
    const out = middleware(req, res, next);
    if (out && typeof out.then === 'function') out.catch((e) => resolve({ nextArg: e, res }));
  });
}

module.exports = { fakeReq, fakeRes, run };
