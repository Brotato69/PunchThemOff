# Simpler menus and shop — the owner's UI and shop update

> **Status, 28 Dec 2026: merged, built and tested in Studio, on seven screen sizes and also with two real players.** This is
> the text that came with the owner's package. Where the game differs from it, `docs/design.md` counts and `DECISIONS.md`
> says why. What was tested of the package's checklist, and what not, is in `PLAYTEST-LOG.md`. What is different now:
>
> - Everything at the top of the screen stands in one column, so nothing there can lie over anything else. On a phone the
>   coins, the gear, the banner and Sit out share one row.
> - On a phone the shop's cards are low and wide, with the picture beside the words, and the filter stands beside the tabs.
> - The shop's small windows take no presses until the player has stopped pressing for 0.4 seconds: a double click on an
>   expensive item went straight through the question.
> - The menus also stay away in the three seconds between two rounds of Punch-a-Pop.
> - A controller's selection follows every window (`src/client/UI/Focus.luau`), and presses on a window never punch.
> - The payout has a place of its own on every kind of screen (`src/shared/Game/PayoutLayout.luau`) and waits while a window
>   is open. The knock-off feed stands lower, clear of the winner's name.
> - `CategoryPage` is gone, with the dots on the shop's tabs and the panel beside the cards: nothing used them any more.

## Why
The latest source uses six equal-size lobby menu buttons and seven shop tabs for just twelve coin cosmetics across five sale categories. The layout is particularly competitive for attention with movement, jumping and punching on mobile. We retain all gameplay and cosmetics but reveal UI only when useful.

## HUD state matrix
| State | Visible custom UI |
|---|---|
| Fresh account, profile loading | Existing loading/failure handling; no shopping menus. |
| Tutorial unfinished, never entered a match this visit | Three-hit dummy prompt, available wallet balance, match status, AFK and compact Settings. No main Shop/Locker/Rewards entry; weekly showcase purchase prompts disabled. |
| Normal lobby / sidelined | Shop, Locker, Rewards, compact Settings, coins, active bonus labels, relevant match status and AFK. |
| Actively playing Punch-a-Pop | Existing score/timer and relevant match status; wallet and main menus hidden. Settings accessible; AFK return visible if already AFK. |
| Match begins | Shop, Locker, Rewards and open Settings close, touch controls return. Fighting HUD stays as implemented. |
| Fighting | Existing combat/phase/remaining-player UI, movement/punch/jump and compact gear. No shop/locker/reward access. |
| Knocked out and spectating | Existing spectator arrows and Back to lobby. No primary shopping menus. |
| Match ends | Existing payout, XP, rewards and replay flow. |

Tutorial completion comes from the synchronized server profile, not a client grant. The local enteredMatch flag only unlocks the menus for this visit if an actual match began first. It does not mark the tutorial done, alter readiness or pay coins. The user can do the dummy tutorial later; on next visit the authoritative tutorial flag is respected. Settings closes automatically at the start of the fight so controls cannot remain locked. It remains intentionally reachable while fighting.

## Shop
- Featured opens existing WeekPage and rotation; no new countdown, purchase pressure or artificial scarcity.
- Cosmetics page lists categories with at least one coin-sale item, ordered by Catalogue.CATEGORIES, excluding titles, pass rewards and Robux-only items. All category sections visible by default; optional filter opens a small scrollable modal. Titles are still earned/available in Locker.
- Robux retains coin bundles, active boost and exclusive cosmetics. The two redundant '+' shortcuts were removed because the Robux destination is always accessible inside the shop.
- Cards have preview art, name, rarity and passive price or ownership label. Select the whole card to preview. A single item detail overlay on both wide and narrow screens contains the original animated scene and Buy/Equip action. Expensive confirmation and insufficient-coins feedback remain unchanged. No direct cosmetic purchase from a grid card.
- Locker links to the coin item's category filter or to Robux with the exact ID chosen; the shop's permanent highlighted tab maps the category to Cosmetics. Weekly physical showcase links still open Featured. Existing server buy/equip code, catalogue, prices, offers, and receipts are unchanged.
- Robux packs and boosts are offers rather than cosmetics; their existing anchored purchase buttons remain. No placeholders treated as live prices.
- The old CategoryPage module remains for compatibility; the actual ShopWindow no longer mounts it. Do not delete until verifying previews/other callers.
- Existing art, names, icons and tropical surf shop style are retained. The new gift icon is built using the same procedural style.

## Rewards and AFK
Single Rewards entry with two existing destinations. Dot is the union of existing pass-tier news and weekly boxes waiting. Locker retains its newly owned dot. Shop no longer advertises affordability with a dot. Closing a child window goes back to gameplay; selecting Rewards again opens the chooser. On wide screens the Rewards button can return directly to chooser while a child is open.
AFK is explicit, small and contextual by match status (Sit out / AFK: Play). Uses the existing Net.setAfk call and server-confirmed AFK state, never local-only state. AFK can still be deactivated in the park when active.

## Implementation notes
UI state rules and shop navigation helpers in shared/Game/UiNavigation.luau with Jest specs. Hud orchestrates windows; ShopWindow mounts mapped pages and modal previews; CosmeticsPage draws grouped sections. Existing Vide, MenuWindow, ShopStyle, ItemPanel, ShopDesk, ActionButton, and ShopActions are reused. Net.shopUi adds analytics-only signals; GameAnalytics owns the server limiter and dedup. No datastore schema changes.

The previous design conversation mentioned a possible post-match selected-cosmetic savings goal. That is a later optional experiment, not part of this patch: it would need an explicit selection/favourite system and owner agreement, and should not complicate the new HUD. No economy rebalance, content or monetization change is included.

## Measurement plan
Do not claim retention gains before measuring. Compare a stable before/after cohort on the same release and traffic mix (especially device, new vs returning, server population). Let enough sessions accumulate; annotate deployment date and avoid simultaneous balance experiments if possible.

### Already tracked in GitHub baseline
Journey funnel: Joined, Playable, FirstFight, match endings and second fight. Server timing such as TimeToFirstFight, TimeToFirstPunch, TimeToFirstHit; SessionExitSeconds partitioned by Loading/BeforeFirstFight/Eliminated/AfterFightStart; FightsPerSession; tutorial completion and pop rounds. Server economy logs coins spent for real purchases; TimeToFirstSessionCosmetic on first confirmed coin purchase per visit. Roblox-native Robux transactions remain authoritative.

### Added in code
| Event | Meaning |
|---|---|
| ShopOpened | At least one shop opening in the visit. |
| ShopSectionViewed | A distinct destination/filter viewed in the visit; Section breakdown uses known IDs Picks, Cosmetics, Robux or category. |
| ShopItemPreviewed | A distinct valid cosmetic previewed in the visit; category breakdown (not user-provided text). |
| ShopClosedWithoutPreview | At least one observed open/close of shop without selecting an item. Disconnection may not send this. |

Client events are approximate signals, not economy evidence. Remote accepts a whitelist and bounded string, server checks profile readiness, whitelists category/item IDs, token bucket (burst 8, 3/sec), deduplicates event+value per visit, maximum 40 distinct events. Session cleanup on leave. No reward or game action. Rapid browsing may be sampled/dropped. For the preview count, several separate items of the same category may count; do not treat event counts as unique players. Use unique player/visit cohorts where supported by your reporting. Confirmed purchase uses existing server economy data, not a client request. If desired, later add a server-confirmed manual equip metric in CosmeticsService (not implemented here).

### Acceptance metrics
- First-minute exits (including before first fight): lower is desirable; separate Loading exits from playable.
- Median time to first punch and first fight: lower is desirable.
- First fight reached / Playable; second fight reached / First fight: higher is desirable.
- Day 1 and Day 7 retention, average session length and matches/session: improve without lowering healthy gameplay participation.
- Shop open and preview engagement; confirmed cosmetic purchase conversion. Watch navigation friction and whether players reach the intended section.
- Check the same metrics for mobile vs desktop, new vs returning players.

Suggested interpretation: more shop visits alone is not success; unnecessary shop time might hurt first-fight participation. Prioritize gameplay flow and ensure purchases remain deliberate. Do not change rewards/prices because of one noisy sample.
