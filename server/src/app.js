const express = require('express');
const auth = require('./auth');
const auctions = require('./auctions');
const validate = require('./validate');
const { ApiError } = require('./errors');

function createApp(pool, live) {
  const app = express();
  const signedIn = auth.requireUser(pool);
  app.disable('x-powered-by');

  // The web build runs on another address. Logins use a header, not a cookie, so * is safe here.
  app.use((req, res, next) => {
    res.set({
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Headers': 'Authorization, Content-Type',
      'Access-Control-Allow-Methods': 'GET, POST',
    });
    if (req.method === 'OPTIONS') return res.sendStatus(204);
    next();
  });
  app.use(express.json({ limit: '20kb' }));

  app.get('/health', async (req, res) => {
    await pool.query('SELECT 1');
    res.json({ status: 'ok' });
  });

  app.post('/api/register', async (req, res) => {
    res.status(201).json(await auth.register(pool, validate.registration(req.body)));
  });
  app.post('/api/login', async (req, res) => {
    res.json(await auth.login(pool, req.body));
  });

  app.get('/api/items', async (req, res) => {
    res.json(await auctions.listItems(pool, req.query));
  });
  app.get('/api/items/:id', async (req, res) => {
    res.json(await auctions.getItem(pool, validate.id(req.params.id)));
  });
  app.get('/api/items/:id/live', async (req, res) => {
    const id = validate.id(req.params.id);
    await auctions.getItem(pool, id); // 404 if there is no such item
    live.watch(id, res);
  });
  app.post('/api/items', signedIn, async (req, res) => {
    res.status(201).json(await auctions.createItem(pool, req.user, validate.newItem(req.body)));
  });
  app.post('/api/items/:id/bids', signedIn, async (req, res) => {
    const amount = validate.rupees(req.body, 'amount');
    res.status(201).json(await auctions.placeBid(pool, req.user, validate.id(req.params.id), amount));
  });
  app.get('/api/me/bids', signedIn, async (req, res) => {
    res.json(await auctions.myBids(pool, req.user));
  });

  app.use((req, res) => res.status(404).json({ error: 'NOT_FOUND', message: 'No such address' }));

  // Express 5 sends errors from async handlers here by itself.
  app.use((err, req, res, next) => {
    if (res.headersSent) return next(err);
    if (err instanceof ApiError) {
      return res.status(err.status).json({ error: err.code, message: err.message, ...err.extra });
    }
    if (err.status >= 400 && err.status < 500) {
      return res.status(err.status).json({ error: 'INVALID_INPUT', message: 'The request could not be read' });
    }
    console.error(err);
    res.status(500).json({ error: 'SERVER_ERROR', message: 'Something went wrong' });
  });

  return app;
}

module.exports = { createApp };
