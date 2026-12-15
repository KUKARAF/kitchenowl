# KitchenOwl fork: urgent products

Fork of [KitchenOwl](https://github.com/TomBursch/kitchenowl) (AGPL-3.0). Only the app differs; it works with the official KitchenOwl server.

- Long-press an item and tap the red exclamation mark to mark it urgent. The item and its category turn red on every phone with this app.
- An item stays urgent until it is unmarked, bought or removed. If that happens in the official app or on the web, the next phone that opens this app clears it.
- Urgent products are stored on [priority-notify](https://github.com/KUKARAF/priority-notify) (`/api/produce/urgent`), not in KitchenOwl. Set a token with the **RW produce** permission under Settings → Urgent products. Everyone in the household needs a token from the same account.
- Incomplete rows of item cards are centered.

The app ID is `page.osmosis.kitchenowl`, so it installs next to the official app. Every push to `main` builds a signed APK and publishes it as a release.

## Updating from upstream

```bash
git fetch upstream && git merge upstream/main
```

The upstream workflows are deleted here. If a merge brings them back as conflicts, delete them again.
