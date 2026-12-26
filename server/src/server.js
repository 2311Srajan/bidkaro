const { createPool, migrate } = require('./db');
const { createApp } = require('./app');
const { LiveUpdates } = require('./live');

const DATABASE_URL = process.env.DATABASE_URL ?? 'postgres://bidkaro:bidkaro@localhost:5432/bidkaro';
const PORT = process.env.PORT ?? 3000;

async function main() {
  const pool = createPool(DATABASE_URL);
  await migrate(pool);
  const live = new LiveUpdates(pool, DATABASE_URL);
  await live.start();
  const server = createApp(pool, live).listen(PORT, () => console.log(`BidKaro API on port ${PORT}`));

  const stop = async () => {
    await live.stop();
    server.close(() => pool.end());
  };
  process.on('SIGTERM', stop);
  process.on('SIGINT', stop);
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
