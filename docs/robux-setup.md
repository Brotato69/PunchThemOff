# Selling things for Robux: making the products

The game sells nine things for Robux (stage 10 of the design):

- **Developer products** can be bought again and again: the four coin bundles, the 2x coin boost, and the premium
  Battle Pass (a new product every season).
- **Game passes** are bought once and owned forever: the three exclusive cosmetics.

Each one has an id in `src/shared/Config.luau`, in the `robux` section. While an id is 0, the shop shows that offer as
"Coming soon" and nobody can buy it. Only you can make the products, because they belong to your game. Roblox does not
let you delete a product or a pass once it is made, so check the name and picture before saving.

## Developer products (coin bundles, boost, premium pass)

1. Open the Creator Hub, go to Creations, pick the game, then **Monetization → Developer Products → Create developer
   product**.
2. Upload an icon (at most 512 × 512, png, jpg or bmp; Roblox shows it in a circle), type a name and a description,
   pick a category and set the price.
3. Press **Save Changes**. Hover over the product's picture, press **⋯** and choose **Copy Asset ID**.
4. Paste the id into `Config.luau` in the place the table below says, instead of the 0.

| Offer | Price I suggest (Robux) | Where its id goes in `Config.luau` |
|---|---|---|
| 1,000 coins | 99 | `coinBundles`, first line: `productId` |
| 3,000 coins | 249 | `coinBundles`, second line |
| 8,000 coins | 549 | `coinBundles`, third line |
| 20,000 coins | 1,199 | `coinBundles`, fourth line |
| 2x coins for 1 hour | 99 | `boost`: `productId` |
| Premium pass, season 1 | 399 | `premium`: the first number in `products = { 0 }` |

Every new season needs its own premium product: make it before the season starts and add its id as the next number in
`products` (season 2 is the second number, and so on).

## Game passes (the exclusives)

1. In the same game, go to **Monetization → Passes → Create pass**.
2. Upload an icon, type a name and a description, pick a category, and press **Create pass**.
3. Open the pass's sales settings, put it on sale and set the price. A pass is off sale until you do this.
4. Leave **free trials** off for these passes (a new pass has them off). Roblox's free trial lends a pass for one
   visit, but the game gives an exclusive for good, so it gives it only to players who bought the pass: a player
   trying it would get nothing.
5. Hover over the pass's picture, press **⋯** and choose **Copy Asset ID**, and paste it into `Config.luau`:

| Exclusive | Price I suggest (Robux) | Where its id goes in `Config.luau` |
|---|---|---|
| Galaxy Glove (Legendary glove) | 499 | `exclusives`, first line: `passId` |
| Rainbow Blast (Legendary hit effect) | 399 | `exclusives`, second line |
| Mega Punch (Epic comic text) | 249 | `exclusives`, third line |

## Prices

The prices in `Config.luau` are only my suggestions, to help you choose. The shop shows the price Roblox has for each
product, so if you set or change a price in the Creator Hub, players see the new price the next time they join, with
no change to the game.

## Checking it in Studio

Purchases in Studio are test purchases and cost no Robux. After pasting the ids:

1. Start a playtest and open the **Shop** and its **Robux** tab. (A new player sees the Shop after three punches on
   the training dummy.)
2. Press an offer's price and confirm Roblox's test purchase.
3. The coins, the boost or the item should arrive at once, with a pop-up once the window is closed. The Output shows a
   line like `[Shop] ... bought coins_1000 with Robux`.
4. For the premium pass, open **Rewards**, then **Battle Pass**, and press **Get Premium**.

## Selling outside the game (optional)

Roblox can also show products on its home page and after a player buys Robux, if you mark them **Listed** under
**Monetization → Shop**. The game already pays for a purchase made outside it the next time the player joins. I would
not list the premium pass: it only unlocks the season it was made for.
