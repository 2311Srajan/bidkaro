const fs = require('node:fs');
const path = require('node:path');
const { Pool } = require('pg');

function createPool(connectionString) {
  const pool = new Pool({ connectionString, max: 10 });
  // Without this listener, a dropped idle connection would crash the process.
  pool.on('error', (err) => console.error('database connection lost:', err.message));
  return pool;
}

async function migrate(pool) {
  await pool.query(fs.readFileSync(path.join(__dirname, 'schema.sql'), 'utf8'));
}

/** Runs [work] in one transaction: everything is saved, or nothing is. */
async function inTransaction(pool, work) {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const result = await work(client);
    await client.query('COMMIT');
    return result;
  } catch (err) {
    await client.query('ROLLBACK').catch(() => {});
    throw err;
  } finally {
    client.release();
  }
}

module.exports = { createPool, migrate, inTransaction };
