// Fills an empty database with sample people and items: npm run seed
const { createPool, migrate } = require('./db');
const { hashPassword } = require('./auth');
const { createItem, placeBid } = require('./auctions');

const ITEMS = [
  ['PlayStation 4 Slim, 500 GB', 'Two controllers and three games. Works well, small scratch on top.', 'Gaming', 9000, 250, 5],
  ['Canon EOS 1500D with 18-55 mm lens', 'About 12,000 shots. Charger, strap and bag included.', 'Cameras', 18000, 500, 26],
  ['Titan automatic watch', 'Serviced last year. Original box, no bill.', 'Watches', 4500, 100, 2],
  ['1983 World Cup commemorative coin', 'From my grandfather\'s collection.', 'Collectibles', 800, 50, 50],
  ['Mechanical keyboard, brown switches', 'Used for six months. All keys work.', 'Gaming', 1500, 50, 9],
];

async function main() {
  const pool = createPool(process.env.DATABASE_URL ?? 'postgres://bidkaro:bidkaro@localhost:5432/bidkaro');
  await migrate(pool);
  const existing = await pool.query('SELECT 1 FROM users LIMIT 1');
  if (existing.rows[0]) {
    console.log('The database already has data. Nothing added.');
  } else {
    const people = [];
    for (const name of ['Asha', 'Ravi', 'Meera']) {
      const { rows } = await pool.query(
        'INSERT INTO users (name, email, password_hash) VALUES ($1, $2, $3) RETURNING id, name',
        [name, `${name.toLowerCase()}@example.com`, await hashPassword('demo-pass-123')],
      );
      people.push(rows[0]);
    }
    const [asha, ravi, meera] = people;
    const ids = [];
    for (const [title, description, category, startPrice, minStep, hours] of ITEMS) {
      ids.push((await createItem(pool, asha, { title, description, category, startPrice, minStep, hours })).id);
    }
    await placeBid(pool, ravi, ids[0], 9000);
    await placeBid(pool, meera, ids[0], 9500);
    await placeBid(pool, ravi, ids[2], 4500);
    console.log('Added 3 people and 5 items. Log in as ravi@example.com with demo-pass-123.');
  }
  await pool.end();
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
