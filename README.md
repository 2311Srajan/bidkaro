# BidKaro

**Author:** Srajan Mishra ([GitHub](https://github.com/2311Srajan) · [LinkedIn](https://linkedin.com/in/srajanmishra23))

A small app for buying and selling second-hand items by bidding. **Flutter** app, **Node.js + Express** API, **PostgreSQL** database.

[Watch the 30-second demo](https://drive.google.com/file/d/12aVy5KeWvSv6BcZeJPJSSoKf8-p1UqU4/view), recorded from the web build.

| Items | Someone else bids: the price changes by itself | Your bid | My bids |
|---|---|---|---|
| ![Items](docs/items.png) | ![Live price](docs/live.png) | ![Highest bidder](docs/bid.png) | ![My bids](docs/my-bids.png) |

## What it does

- List an item with a starting price, a smallest increase and an end time.
- Search, filter by category and bid.
- Everyone with the item open sees a new bid straight away.
- "My bids" shows Leading, Outbid, Won or Lost.
- A bid in the last two minutes moves the end to two minutes from now, so nobody wins just by bidding in the final second.

## Run it

Needs Docker, Node.js 20+ and Flutter.

```bash
docker compose up -d --build                      # PostgreSQL and the API on port 3000
cd server && npm install && npm run seed          # sample people and items
cd ../app && flutter run                          # Android emulator
```

Log in as `ravi@example.com` or `meera@example.com` with `demo-pass-123`.

On a real phone, use your computer's address: `flutter run --dart-define=API_URL=http://192.168.1.5:3000`

## How it works

### Two people bid at the same moment
`placeBid` in [`server/src/auctions.js`](server/src/auctions.js) runs in one transaction and starts with `SELECT ... FOR UPDATE`. That locks the item's row, so bids on one item wait in line and each sees the price left by the one before. Bids on other items are not held up.

The clock is read **after** getting the lock. `now()` in PostgreSQL is the time the transaction started, so a bid that waited past the end would otherwise be accepted.

### Live prices
1. A saved bid sends a PostgreSQL `NOTIFY`, which is delivered only if the transaction commits.
2. The API is listening, and sends the item to everyone who has it open, using Server-Sent Events.
3. The app reconnects by itself after a lost connection and reloads the item to catch up.

Because PostgreSQL carries the message, this also works with more than one API server.

### Old replies never replace newer ones
A slow reply can arrive after a live update. Bids only go up, so [`item_cubit.dart`](app/lib/cubit/item_cubit.dart) keeps whichever version has more bids. Search does the same with a request number.

### Logins
Passwords are hashed with scrypt and a random salt. The database holds only a SHA-256 hash of each login token, which works for 7 days.

## API

| Method | Address | Login | Result |
|---|---|---|---|
| `POST` | `/api/register`, `/api/login` | | token and user |
| `GET` | `/api/items?search=&category=` | | up to 100 items |
| `GET` | `/api/items/:id` | | item with its latest 20 bids |
| `GET` | `/api/items/:id/live` | | the item again after every bid (Server-Sent Events) |
| `POST` | `/api/items` | yes | `201` |
| `POST` | `/api/items/:id/bids` `{"amount": 1100}` | yes | `201`, or `409 BID_TOO_LOW` with `nextBid` |
| `GET` | `/api/me/bids` | yes | your bids and where you stand |

Errors look like `{"error": "BID_TOO_LOW", "message": "Bid at least ₹1100"}`.

## Tests

```bash
cd server && npm test       # 15 tests, needs PostgreSQL with a bidkaro_test database
cd app && flutter test      # 19 tests, no server needed
```

- **50 people bid the same amount at once:** exactly 1 is accepted.
- **50 different bids at once:** the highest wins and the saved price never goes down.
- **A bid that waited for the lock past the end** is refused.
- **Another test** runs the app's own API code against the real server: two people bid and see each other live.

GitHub Actions runs all of them and builds the Android app on every push.

## Limits

- No payments, photos, chat or delivery.
- Email addresses are not checked, and there is no password reset or limit on login attempts.
- The login is kept in memory, so closing the app logs you out.
- The countdown uses the phone's clock. The server decides when an auction has ended.
- The API address in a real release must use HTTPS. The release build is signed with the debug key.

Built with AI coding tools.
