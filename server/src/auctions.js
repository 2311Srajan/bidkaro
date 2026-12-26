const { inTransaction } = require('./db');
const { ApiError } = require('./errors');

// A bid in the last two minutes moves the end to two minutes from now,
// so nobody can win just by bidding in the final second.
const EXTEND_SECONDS = 120;

const COLUMNS = `i.*, s.name AS seller_name, h.name AS highest_bidder_name,
  i.ends_at <= clock_timestamp() AS ended`;
const ITEMS = `items i
  JOIN users s ON s.id = i.seller_id
  LEFT JOIN users h ON h.id = i.highest_bidder_id`;

const nextBid = (row) => (row.current_price === null ? row.start_price : row.current_price + row.min_step);

const toItem = (row) => ({
  id: row.id,
  title: row.title,
  description: row.description,
  category: row.category,
  sellerId: row.seller_id,
  sellerName: row.seller_name,
  startPrice: row.start_price,
  currentPrice: row.current_price,
  nextBid: nextBid(row),
  bidCount: row.bid_count,
  highestBidderId: row.highest_bidder_id,
  highestBidderName: row.highest_bidder_name,
  endsAt: row.ends_at.toISOString(),
  ended: row.ended,
});

/** Open auctions first (ending soonest at the top), then finished ones. */
async function listItems(pool, { search = '', category = '' } = {}) {
  const { rows } = await pool.query(
    `SELECT ${COLUMNS} FROM ${ITEMS}
     WHERE ($1 = '' OR strpos(lower(i.title), lower($1)) > 0)
       AND ($2 = '' OR i.category = $2)
     ORDER BY i.ends_at <= clock_timestamp(), abs(extract(epoch FROM i.ends_at - clock_timestamp()))
     LIMIT 100`,
    [String(search).trim(), String(category)],
  );
  return rows.map(toItem);
}

async function getItem(pool, id) {
  const { rows } = await pool.query(`SELECT ${COLUMNS} FROM ${ITEMS} WHERE i.id = $1`, [id]);
  if (!rows[0]) throw new ApiError(404, 'NOT_FOUND', 'Item not found');
  const bids = await pool.query(
    `SELECT b.amount, u.name AS "bidderName", b.created_at AS "createdAt"
     FROM bids b JOIN users u ON u.id = b.bidder_id
     WHERE b.item_id = $1 ORDER BY b.amount DESC LIMIT 20`,
    [id],
  );
  return { ...toItem(rows[0]), bids: bids.rows };
}

async function createItem(pool, seller, item) {
  const { rows } = await pool.query(
    `INSERT INTO items (seller_id, title, description, category, start_price, min_step, ends_at)
     VALUES ($1, $2, $3, $4, $5, $6, now() + make_interval(hours => $7)) RETURNING id`,
    [seller.id, item.title, item.description, item.category, item.startPrice, item.minStep, item.hours],
  );
  return getItem(pool, rows[0].id);
}

/**
 * Places a bid. The important part is FOR UPDATE: it locks the item's row, so bids on the
 * same item wait in line and each one sees the price left by the one before it.
 * Bids on other items are not held up.
 */
async function placeBid(pool, bidder, itemId, amount) {
  await inTransaction(pool, async (db) => {
    const { rows } = await db.query('SELECT * FROM items WHERE id = $1 FOR UPDATE', [itemId]);
    const item = rows[0];
    if (!item) throw new ApiError(404, 'NOT_FOUND', 'Item not found');

    // Read the clock after getting the lock. now() would be the time the transaction
    // started, which could be before the auction ended if this bid had to wait.
    const clock = await db.query('SELECT clock_timestamp() AS now');
    if (item.ends_at <= clock.rows[0].now) {
      throw new ApiError(409, 'AUCTION_ENDED', 'This auction has ended');
    }
    if (item.seller_id === bidder.id) {
      throw new ApiError(403, 'OWN_ITEM', 'You cannot bid on your own item');
    }
    if (item.highest_bidder_id === bidder.id) {
      throw new ApiError(409, 'ALREADY_HIGHEST', 'You already have the highest bid');
    }
    if (amount < nextBid(item)) {
      throw new ApiError(409, 'BID_TOO_LOW', `Bid at least ₹${nextBid(item)}`, { nextBid: nextBid(item) });
    }

    await db.query('INSERT INTO bids (item_id, bidder_id, amount) VALUES ($1, $2, $3)', [itemId, bidder.id, amount]);
    await db.query(
      `UPDATE items
       SET current_price = $2, highest_bidder_id = $3, bid_count = bid_count + 1,
           ends_at = GREATEST(ends_at, clock_timestamp() + make_interval(secs => $4))
       WHERE id = $1`,
      [itemId, amount, bidder.id, EXTEND_SECONDS],
    );
    // PostgreSQL delivers this only if the transaction commits.
    await db.query(`SELECT pg_notify('item_changed', $1)`, [String(itemId)]);
  });
  return getItem(pool, itemId);
}

/** Every item the user has bid on, with where they stand. */
async function myBids(pool, user) {
  const { rows } = await pool.query(
    `SELECT ${COLUMNS}, m.my_bid FROM ${ITEMS}
     JOIN (SELECT item_id, max(amount) AS my_bid FROM bids WHERE bidder_id = $1 GROUP BY item_id) m
       ON m.item_id = i.id
     ORDER BY i.ends_at DESC`,
    [user.id],
  );
  return rows.map((row) => {
    const leading = row.highest_bidder_id === user.id;
    const standing = row.ended ? (leading ? 'won' : 'lost') : leading ? 'leading' : 'outbid';
    return { ...toItem(row), myBid: row.my_bid, standing };
  });
}

module.exports = { listItems, getItem, createItem, placeBid, myBids };
