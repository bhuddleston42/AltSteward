# Alt Steward

Alt Steward keeps dated snapshots of your characters so you can find an item or inspect an alt without logging through the whole roster.

![Character details, equipment and guild membership](https://media.forgecdn.net/attachments/2350/947/alt-steward-character-png.png)

Alt Steward starts with your character’s faction on every tab. Check **Both factions** to include your other alts in search results, character and guild lists, gold totals, and item tooltips. Uncheck it to return to your faction. Each character remembers their choice. Shared account bank stock appears once in either view.

## Named settings profiles

Open **Profiles** to save display preferences. Each character starts with a separate profile. Choose a profile under **Current profile** to share future edits. **Copy from** replaces the active settings once. Use **Save as** first if you want a separate copy. Switching profiles takes effect in game.

Display settings only. Your roster, bags and hidden characters stay as they are.

## Guild membership

Open **Characters** and choose **All guilds** to filter by guild, **Unguilded** or **Guild not recorded**. Search by guild name or rank. Select a character to see the last observed rank and how old the observation is. Each character records their own membership when played. Older records stay separate from confirmed unguilded characters.

## Item tooltip counts

**Last known** shows what was observed in bags and banks, including the shared account bank once. **Mail** is a separate count of unexpired attachments from fully observed inboxes. Outgoing drafts, mail in transit, equipped gear and auctions do not enter the inventory total. Observations can be from different times.

Hold **Shift** for each character’s bags, bank, mailbox and observation ages. **Live** uses your current bags. **?** means no observation and **0** means an observed location had none. Open a bank or mailbox to refresh its snapshot. Alt Steward uses the newest matching observation for each character and location, including Daylight snapshots, and skips hidden characters.

Counts start enabled. Click **Tooltip counts** in Alt Steward or use `/as counts off` and `/as counts on` (`/altstew` also works). To show only Alt Steward's inventory count, leave prices and inventory collection enabled and change just these display settings.

- In **TSM → Settings → Tooltip Settings → Inventory**, turn off **Full inventory** and **Simple inventory**.
- In **Daylight → Bags → Bank and alts**, turn off **Item counts on tooltips**.

## Order a craft

Open **Crafting**, search for a recipe such as Linen Bag and select the character who knows it. Choose **Order item**, enter the number of finished items and review the materials. **Send materials from my bags** adds a task for you to supply what you can. Choose **Place order** to save the request.

Orders use Mail Steward on both characters. **Fill orders** at a mailbox prepares the attachments for your review. You still click **Send**. The crafter can also see the request in Profession Steward under **Help alts**.

## Search and browse

- Search bags, bank slots, mailbox attachments and equipped items across recorded characters.
- To clean up an old roster entry, select the character under **Characters**, click **Hide character**, and confirm the name. Hidden characters are excluded from account totals, searches and alt upgrade suggestions. **Restore character…** brings them back.
- Open **/as bags** to see each character’s equipped bag names, capacities and empty bag slots. Older Daylight snapshots can supply sizes before the character is played again. Bag Steward can use these records to recommend a spare bag for a particular alt.
- After Mail Steward successfully sends a recommended bag, other characters see that slot as covered. A recorded upgrade clears the reservation. Unclaimed deliveries age out after 30 days.
- Bag Steward, Mail Steward and Profession Steward use recorded equipment to suggest upgrades for specific alts. Each comparison checks the actual slots, including both rings, both trinkets and both hands. A lost effect, unverified requirement or incomplete item data can withhold a suggestion.
- For armor that fits a single slot, Alt Steward also checks the recipient’s last recorded bags. If they already carry a wearable piece that beats both the proposed item and their equipped piece, you can save the materials and postage.
- For **Poise**, play each alt once with both addons enabled. **Characters** shows the scoring source above the equipment. Alt Steward saves the main scale’s effective weights, including level, talents and custom edits. Extra tracked scales are fine. For tied or unspent trees, or to distinguish Feral Cat and Bear, choose a main scale in Poise on that alt. Revisit the alt after a Poise update or a change to shared weights.
- With no usable Poise profile, a single visible **Pawn** scale can score tradeoffs. Otherwise, suggestions require an empty usable slot or a gain without a measured stat loss. Offline Poise comparisons skip effects that depend on hit caps, weapon skills, flat swing damage or set bonuses.
- The first visit on this build records known weapon proficiencies and empty gear slots. Older snapshots still support occupied-slot comparisons. Confirmed deliveries reserve the recipient's slot until the item is observed equipped or the mail expires.
- Inspect equipment, gold, rested XP, professions, learned recipes and ingredients.
- Search learned spell ranks and committed active-build talents.
- View recorded reputation and instance lockouts.
- Filter by character and storage location; inspect results with native item tooltips.

Open **/as** or the **Alt Steward** broker. Examples: **/as linen**, **/as recipes**, **/as spells Fireball**, **/as talents**. The short command registers only when unclaimed; **/altstew** and **/astew** remain available.

**Daylight is optional.** With Daylight loaded, Alt Steward uses its native controls and colors. Otherwise it runs independently, using ForeverForge styling when that is available. Bank alts do not need a full UI suite.

Play each character once to record it. Visit its bank and mailbox to capture those contents, and open its professions to record learned recipes. Every section shows when it was observed. Offline snapshots can become stale; Alt Steward does not log in other characters, send mail, equip gear, craft, or change bank recipients.

Rested Ledger is optional and supplies its Well Rested calculation when installed. Without it, Alt Steward displays the last observed rested amount. Existing matching Daylight inventory snapshots and Forever Roster identities can seed the initial view through read-only adapters.

For **WoW: Forever**. This first public version focuses on search and inspection; guild storage, auction tracking and shopping lists are outside its current scope.

## What's a broker?

For a compact balance, choose **Alt Steward Gold** in **Daylight → Info Panel → Data Texts** or in your broker display. It shows whole gold, switching to silver or copper below one gold. Hover for the exact balance, session gain or loss and last known balances across both factions on this realm and ruleset. The gold display excludes hidden characters and works independently of the roster’s faction filter. Left-click to open bags or right-click for Alt Steward.

Log in once on each alt with Alt Steward enabled to refresh its balance. An asterisk marks a saved Daylight balance. Characters awaiting a fresh reading are excluded from the recorded total.

A broker is a small icon or live readout from an addon. Hover over **Alt Steward** for last known gold and recent characters on this realm with your faction filter. Click to open the roster.

- **Ellesmere UI** — In Data Bars, add a **Broker Plugin** block and choose the source.
- **Daylight** — Pick the broker for a **Data Texts** slot in the Info Panel.
- **Standalone bars** — Try [Broker Steward](https://github.com/bhuddleston42/BrokerWarden), Titan Panel or Bazooka. One display is enough.

## UI support

Your character roster picks up **Daylight** controls and colors or **ForeverForge** panels and fonts automatically. Bank alts can use the full roster with the standard **Blizzard UI**. The **Profiles** window also supports **Ellesmere UI**.

## Support

Report reproducible problems through this repository's Issues tab. Include the addon version, client version and relevant error text.

## Report an issue

[Report an issue on GitHub](https://github.com/bhuddleston42/AltSteward/issues). Include your addon version, what you did, and what happened. Remove personal details from screenshots and error messages.

## Other addons worth trying

I've used Thaoky's [Altoholic](https://www.curseforge.com/wow/addons/altoholic) in the past. If you're exploring other ways to manage your alts, it's well worth a look.
