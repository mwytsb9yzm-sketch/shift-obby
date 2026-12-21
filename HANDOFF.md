# ShiftObby: developer handoff

This guide covers everything needed to take this game from "built" to "live on Roblox". The code is finished and tested. The steps below are the parts that need the owner's Roblox account.

**Genre:** Obby · **Place file:** `ShiftObby.rbxlx` · **Source:** `src/` (a Rojo 7 project, see `default.project.json`)

## 1. Open and publish
1. Open `ShiftObby.rbxlx` in Roblox Studio. If you work in an editor instead, run `rojo serve` and sync `src/` with the Rojo plugin.
2. Use File > Publish to Roblox to publish it as a new experience, under the owner's account or group.
3. In Game Settings > Security, turn on **Enable Studio Access to API Services**. Saving won't work in Studio tests without it.
4. In Game Settings > Basic Info, set the name, description and genre. Set **devices** to Computer, Phone, Tablet and Console; the UI scales for all of them.

## 2. Create monetization items and paste in the IDs
All IDs live in `src/shared/Config.luau` and are currently `0`. While an ID is 0, its store button shows "This pass isn't set up yet" instead of breaking. The prices below are the suggested prices from Config.

**Game passes** (Creator Dashboard > Monetization > Passes) go in `Config.GamePasses`:

| Config key | Name | Price |
|---|---|---|
| `VIP` | VIP | 249 R$ |
| `RainbowTrail` | Rainbow Trail | 99 R$ |
| `SpeedCoil` | Speed Coil | 149 R$ |
| `GravityCoil` | Gravity Coil | 199 R$ |
| `DoubleCoins` | 2x Coins | 149 R$ |

**Developer products** (Creator Dashboard > Monetization > Developer Products) go in `Config.Products`:

| Config key | Name | Price |
|---|---|---|
| `SkipStage` | Skip Stage | 19 R$ |
| `Skip5` | Skip 5 Stages | 69 R$ |
| `CoinsSmall` | 500 Coins | 35 R$ |
| `CoinsLarge` | 4,000 Coins | 199 R$ |

**Badges** (Creator Dashboard > Associated Items > Badges) go in `Config.Badges`: `Welcome`, `Stage10`, `Finished`. Any badge whose ID is still 0 is skipped.

Purchases go through `MonetizationService`. Its ProcessReceipt handling is idempotent: each receipt is recorded and the save is written before the purchase is confirmed, so a purchase is never granted twice.

## 3. Before launch (Roblox requirements)
- [ ] Complete the **Experience Questionnaire** (maturity and content rating) in the Creator Dashboard.
- [ ] Upload an icon (512×512) and at least 3 thumbnails (1920×1080). Tip: capture them in Studio from the intro camera shots.
- [ ] Optional: move the experience to a group so revenue and access can be shared.
- [ ] Set the experience to Public.

## 4. Test checklist
Run Studio > Test > Start with 2 or more players, then test again on a real phone.
- [ ] Saving: earn currency, leave, rejoin. The currency should still be there.
- [ ] Each game pass: buy it in Studio (test purchases are free). The perk should work, and the pass should still be owned after rejoining.
- [ ] Each developer product: buy it twice. It should be granted once per purchase.
- [ ] Gifts tile: a red badge should appear after 2 to 3 minutes, and each gift can only be claimed once.
- [ ] Daily reward: it should pop up on first join, and claiming again should say "Come back tomorrow!".
- [ ] Settings (gear button, top-right): the Low graphics, Sound and Guide path toggles should stay set after rejoining.
- [ ] Codes: `LAUNCH`, `SHIFT` (enter them in the Settings code box).
- [ ] Device Emulator (iPhone SE, small Android phone): nothing should overlap, and every button should be reachable.

## 5. What's already built in
- **Saving** (`DataService`, DataStore `ShiftObby_v1`): retries, an autosave every 2 minutes, and saves on leave and on server shutdown. A session lock means hopping between servers can never load an old save. If a save can't load, the player is asked to rejoin instead of being given a blank save.
- **Security:** every RemoteFunction is rate-limited and errors inside handlers are caught (`Net.luau`). All purchases, rewards and progress are checked on the server, and there are no client-to-server events to exploit.
- **Retention:** playtime gifts and a 7-day login streak (`RewardsService`), plus redeem codes, badges and a settings menu with a low-graphics mode (`LaunchService`).
- **Analytics:** onboarding-funnel and economy events go to the Creator Dashboard (Analytics > Funnels and Economy). The funnel shows where new players leave in their first minutes.
- **Performance:** few shadow-casting lights, no shadows on small or neon parts, and moving parts animated on each player's device.

## 6. After launch
- Post new codes with each update: edit `Config.Codes`, then publish.
- Watch D1 retention and the onboarding funnel. If many players drop off before step 3, make the start easier.
- Tune reward amounts in `Config.Rewards` and prices in Config. Keep free rewards well below the Robux packs.

## Known limits
- The game was tested in a headless stand-in for the Roblox engine, not the real engine. In that stand-in, all scripts run without errors, and every check passes: gameplay, purchases, rewards, codes, settings and save locking. The look and feel (lighting, visuals) still needs checking in Studio.
- Sounds use Roblox's built-in sounds only. To add music or sound effects, add asset IDs to `SOUNDS` in `UIKit.luau`.
