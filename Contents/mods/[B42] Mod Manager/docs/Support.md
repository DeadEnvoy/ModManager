# Mod Support Links

Mod Manager lets mod authors add support links to `mod.info`. When a supported link is present, the mod list shows a small support marker, and the mod information panel shows clickable links in the `Support` row.

## The `support` field

Add a single `support` field with one or more comma-separated links:

```
support=https://web.tribute.tg/d/example,https://www.patreon.com/example
```

Spaces after commas are allowed:

```
support=https://web.tribute.tg/d/example, https://www.patreon.com/example
```

The service is detected from the link domain, so the field name does not name the platform. Supported domains:

| Service | Accepted link format |
|---------|----------------------|
| Tribute | `https://web.tribute.tg/...` |
| Ko-fi | `https://ko-fi.com/...` |
| Buy Me a Coffee | `https://buymeacoffee.com/...` |
| DonationAlerts | `https://www.donationalerts.com/...` |
| Patreon | `https://www.patreon.com/...` |
| Boosty | `https://boosty.to/...` |

The value must be the full `https://` link. Usernames, handles, shortened links, and links with another domain are ignored. Each service appears once even if several of its links are listed; the first one wins, and links are displayed in the order they are listed in the field.

## Example

```
name=My Awesome Mod
id=MyAwesomeMod
author=Mod Author
poster=poster.png
support=https://web.tribute.tg/d/example,https://www.patreon.com/example
```

## Invalid values

These values are ignored:

```
support=example
support=patreon.com/example
support=https://example.com/example
```

An invalid link is skipped, and the rest of the list is still shown.
- Links are opened through Steam's link filter when selected in Mod Manager.