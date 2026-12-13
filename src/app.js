const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const morgan = require('morgan');
const mongoose = require('mongoose');
const { env } = require('./config/env');
const resources = require('./resources');
const resourceRoutes = require('./routes/resource.routes');
const { notFound, errorHandler } = require('./middleware/error');

/** requireDb: answer 503 while MongoDB is not connected (used by server.js; off in unit tests). */
function createApp({ requireDb = false, dbWaitMs = 0 } = {}) {
  const app = express();
  // Behind a reverse proxy (Enzonic) the real client IP comes from X-Forwarded-For; needed for rate limiting.
  app.set('trust proxy', env.trustProxy);
  app.use(helmet());
  app.use(cors());
  app.use(express.json({ limit: '1mb' }));
  if (!env.isTest) app.use(morgan('dev'));

  // Lightweight reachability probe used by the Flutter app (internet != server reachable).
  app.get('/api/health', (_req, res) => {
    const db = mongoose.connection.readyState === 1 ? 'connected' : 'disconnected';
    // 200 = API process is up; the app uses "db" to know whether data requests can succeed.
    res.json({ success: true, status: 'ok', db, time: new Date().toISOString() });
  });

  if (requireDb) {
    // While MongoDB is still connecting (restart, cold start) hold the request for a few seconds instead of failing it,
    // so a login right after a restart succeeds. Still 503 if the database does not come up in time.
    app.use('/api', async (_req, res, next) => {
      const deadline = Date.now() + dbWaitMs;
      while (mongoose.connection.readyState !== 1 && Date.now() < deadline) {
        await new Promise((r) => setTimeout(r, 200));
      }
      if (mongoose.connection.readyState === 1) return next();
      return res.status(503).json({ success: false, message: 'Service temporarily unavailable. Please try again shortly.' });
    });
  }

  app.use('/api/auth', require('./routes/auth.routes'));
  app.use('/api/users', require('./routes/user.routes'));
  app.use('/api/admin', require('./routes/admin.routes'));
  app.use('/api/lecturer', require('./routes/lecturer.routes'));
  app.use('/api/student', require('./routes/student.routes'));
  resources.forEach((r) => app.use(`/api/${r.path}`, resourceRoutes(r)));

  app.use(notFound);
  app.use(errorHandler);
  return app;
}

module.exports = { createApp };
