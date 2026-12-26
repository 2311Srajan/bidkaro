const { Client } = require('pg');
const { getItem } = require('./auctions');

/**
 * Pushes an item to everyone who has it open, using Server-Sent Events.
 * PostgreSQL's LISTEN/NOTIFY carries the news, so it also works with several API servers:
 * a bid saved by one server reaches people connected to another.
 */
class LiveUpdates {
  constructor(pool, connectionString) {
    this.pool = pool;
    this.connectionString = connectionString;
    this.watchers = new Map(); // item id -> Set of open responses
    this.stopped = false;
  }

  async start() {
    const client = new Client({ connectionString: this.connectionString });
    client.on('notification', (msg) => this.send(Number(msg.payload)));
    client.on('error', (err) => {
      console.error('live updates connection lost:', err.message);
      this.retry();
    });
    await client.connect();
    await client.query('LISTEN item_changed');
    this.client = client;
    this.heartbeat ??= setInterval(() => this.beat(), 25_000);
  }

  retry() {
    if (this.stopped) return;
    this.retryTimer = setTimeout(() => this.start().catch(() => this.retry()), 2000);
  }

  watch(itemId, res) {
    res.set({ 'Content-Type': 'text/event-stream', 'Cache-Control': 'no-cache', 'X-Accel-Buffering': 'no' });
    res.write(': connected\n\n');
    if (!this.watchers.has(itemId)) this.watchers.set(itemId, new Set());
    this.watchers.get(itemId).add(res);
    res.on('close', () => {
      const open = this.watchers.get(itemId);
      open?.delete(res);
      if (open?.size === 0) this.watchers.delete(itemId);
    });
  }

  async send(itemId) {
    if (!this.watchers.has(itemId)) return;
    try {
      const item = await getItem(this.pool, itemId);
      for (const res of this.watchers.get(itemId) ?? []) res.write(`data: ${JSON.stringify(item)}\n\n`);
    } catch (err) {
      console.error('live update failed:', err.message);
    }
  }

  /** A comment line every 25 seconds stops proxies from closing a quiet connection. */
  beat() {
    for (const open of this.watchers.values()) for (const res of open) res.write(': still here\n\n');
  }

  async stop() {
    this.stopped = true;
    clearInterval(this.heartbeat);
    clearTimeout(this.retryTimer);
    for (const open of this.watchers.values()) for (const res of open) res.end();
    await this.client?.end();
  }
}

module.exports = { LiveUpdates };
