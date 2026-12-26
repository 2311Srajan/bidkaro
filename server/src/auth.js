const crypto = require('node:crypto');
const { promisify } = require('node:util');
const { ApiError } = require('./errors');

const scrypt = promisify(crypto.scrypt);
const sha256 = (value) => crypto.createHash('sha256').update(value).digest('hex');

async function hashPassword(password) {
  const salt = crypto.randomBytes(16);
  const key = await scrypt(password, salt, 32);
  return `${salt.toString('hex')}:${key.toString('hex')}`;
}

async function passwordMatches(password, stored) {
  const [salt, key] = stored.split(':').map((part) => Buffer.from(part, 'hex'));
  return crypto.timingSafeEqual(await scrypt(password, salt, 32), key);
}

async function startSession(pool, user) {
  const token = crypto.randomBytes(32).toString('hex');
  await pool.query(
    `INSERT INTO sessions (token_hash, user_id, expires_at) VALUES ($1, $2, now() + interval '7 days')`,
    [sha256(token), user.id],
  );
  return { token, user: { id: user.id, name: user.name } };
}

async function register(pool, { name, email, password }) {
  const { rows } = await pool.query(
    `INSERT INTO users (name, email, password_hash) VALUES ($1, $2, $3)
     ON CONFLICT (email) DO NOTHING RETURNING id, name`,
    [name, email, await hashPassword(password)],
  );
  if (!rows[0]) throw new ApiError(409, 'EMAIL_TAKEN', 'This email already has an account');
  return startSession(pool, rows[0]);
}

async function login(pool, body) {
  const email = String(body?.email ?? '').trim().toLowerCase();
  const { rows } = await pool.query('SELECT * FROM users WHERE email = $1', [email]);
  const ok = rows[0] && (await passwordMatches(String(body?.password ?? ''), rows[0].password_hash));
  // The same message for both cases, so nobody can use login to find out who has an account.
  if (!ok) throw new ApiError(401, 'WRONG_LOGIN', 'Wrong email or password');
  return startSession(pool, rows[0]);
}

/** Express middleware: puts the logged-in user on req.user, or answers 401. */
function requireUser(pool) {
  return async (req, res, next) => {
    const token = /^Bearer (\w+)$/.exec(req.get('authorization') ?? '')?.[1];
    const { rows } = token
      ? await pool.query(
          `SELECT u.id, u.name FROM sessions s JOIN users u ON u.id = s.user_id
           WHERE s.token_hash = $1 AND s.expires_at > now()`,
          [sha256(token)],
        )
      : { rows: [] };
    if (!rows[0]) throw new ApiError(401, 'LOGIN_REQUIRED', 'Log in to continue');
    req.user = rows[0];
    next();
  };
}

module.exports = { hashPassword, register, login, requireUser };
