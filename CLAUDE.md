OTT streaming platform: UI/UX design and development playbook
Dec 14, 2026 · @Just Nothing
This playbook adapts the VerifyStartup website design and development instructions for a movies and web-series streaming (OTT) platform built for very wide reach across India and abroad. Every rule from the original playbook still applies; this document adds what a streaming product needs on top: video playback, a TV-ready interface, regional languages, content rights and subscription billing. Treat every "must" as a release blocker.
How to use this playbook and the quality bar
Work through the phases in order. Designers own Phases 1–8, engineers own Phases 9–10, product and growth own Phases 11–12, and everyone owns Phase 13.
• As a designer: finish Phases 1–8 before high-fidelity work, and design every screen for phone, web, tablet and TV.
• As a developer: treat Phases 4–13 as acceptance criteria. If a design skips a player state, a TV focus state or an offline state, build it from the rules here.
• As an AI coding assistant's instructions: paste the master prompt from the Appendix into the tool's project instructions and attach this document.
The quality bar (non-negotiable)
1.  Play in 3 taps. From app open to video playing takes 3 taps or fewer for a returning viewer (Continue Watching is always one tap).
2.  Video starts fast and never stalls. Video start time ≤ 2 s on 4G at the 75th percentile, rebuffering under 0.5% of watch time, playback failures under 0.5% of attempts.
3.  Four screens, one product. Every feature works on mobile apps, web, tablet and connected TV (remote control, 10-foot UI). A feature that cannot reach TV is designed for TV first, then scaled down.
4.  Built for Bharat, ready for the world. The app runs on a 2 GB RAM Android phone, plays on a 1 Mbps connection, and ships its interface in at least 10 Indian languages plus English.
5.  Accessible by default. WCAG 2.2 AA on every screen, subtitles on every title, and audio description on every original.
6.  Safe for families. Every title carries an age rating and content descriptors; parental controls and kids profiles work on every device.
7.  Content is protected. Multi-DRM on all paid content and forensic watermarking on premium releases.
8.  Honest money. Prices include tax, cancelling takes the same number of taps as subscribing, and there are no dark patterns.
9.  Every state is designed. Loading, empty, error, offline, buffering, geo-blocked, rights-expired, payment-failed and kids-locked states exist for every view.
10.  One design system. Every color, size, space, radius and motion value comes from a token shared by design and code.
Phase 1 – Discovery, positioning and uniqueness
Reach comes from serving the audience the big platforms serve badly: regional-language, mobile-first and TV-household viewers. India's OTT audience reached 664.9 million in 2026, paid subscriptions grew 16% to 172.6 million, and connected-TV viewers grew 60% to 206.9 million (Ormax via Hollywood Reporter India). Regional languages rose from 27% of OTT consumption in 2020 to 56% in 2025 (FICCI-EY 2026).
1.1 Write the purpose and the wedge
• Write one sentence: "This platform exists so that [audience] can [watch X in Y way], which gets the business [Z]."
• Pick ONE wedge to win first. A platform that tries to beat Netflix, Prime Video and JioHotstar on catalogue size on day one loses.
• Make the wedge visible on the home screen in the first 5 seconds.
Wedge
Who it wins
What makes it unique
Risk
Regional-first premium
Viewers of 1–3 languages (e.g. Bhojpuri, Marathi, Odia, Haryanvi)
Deepest catalogue and originals in those languages, UI fully in the language
Small total market per language
Long-form + vertical micro-series
18–34 mobile viewers
1–2 minute vertical episodes that lead into full films and series of the same story world
High content volume needed weekly
Indie and festival cinema
Cinephiles, film students, diaspora
Curated films with director notes, festival premieres, rent-or-own
Narrow audience; rights cost
Every title in every language
Pan-India families
Dubs and subtitles in 8+ languages on every title, with a language switch on the player
Dubbing cost and quality control
Vertical micro-drama is the fastest-moving format: India's market was about USD 300 million in 2026 (Entrepreneur India), and 89% of viewers discover these shows through social feeds (Meta and Ormax). Design sharing and deep links into the product from day one if you choose this wedge.
1.2 Unique features worth building (pick 3–4, not all)
• Story worlds: a vertical teaser series, the full film and behind-the-scenes clips grouped on one title page.
• Language switch in one tap: change audio and subtitle language mid-play without losing position.
• Watch together: synced playback with friends or family on different devices, with chat or emoji reactions.
• Smart downloads: auto-download the next episode on Wi-Fi and delete the watched one.
• Data saver modes: a visible choice of quality per session with the MB per hour shown (e.g. "Saver ≈ 150 MB/hr").
• Skip and recap: skip intro, skip recap, "previously on" for the next episode, and a chapter view for films.
• Scene search: search by actor, song, dialogue or scene description, not just title.
• Creator and filmmaker portal: independent filmmakers submit films for review, with revenue share.
1.3 Choose the business model
Model
How users pay
Use it when
SVOD
Monthly or yearly subscription
You have exclusive originals and a deep catalogue
AVOD
Free with ads
You need reach in Tier 2/3 markets and on CTV
TVOD
Rent or buy a single title
Premium new releases and direct-to-digital films
Hybrid (recommended)
Free tier with ads + ad-free paid tiers + rentals
You want reach and revenue at once
Sachet / micro-pay
₹ per day, per week, or coins per episode
Micro-series and price-sensitive mobile viewers
Also plan telecom and device bundles early; operators and TV makers are a major acquisition channel in India.
1.4 Research users
• Run 8–12 interviews across metro, Tier 2 and Tier 3 cities, plus 2–3 in-home sessions watching on a TV.
• Build 4 personas at minimum:
    ◦ Metro binge-watcher: watches on phone and laptop, pays for 2–3 services, wants new releases and no ads.
    ◦ Tier 2/3 mobile viewer: prepaid data, budget Android phone, watches in a regional language, price-sensitive.
    ◦ Family TV household: one TV, several profiles, kids, watches together in the evening.
    ◦ Diaspora viewer: abroad, wants home-language films and international payment options.
• Write jobs to be done, e.g. "When I finish work and have 20 minutes, I want something short in my language, so I can relax without committing to a film."
• Map the journey: discover (social clip, ad, friend) → install → first play → sign up → subscribe → habit → renew or churn. Note the page and the drop-off risk at each stage.
1.5 Audit competitors
Review Netflix, Prime Video, JioHotstar, ZEE5, SonyLIV, aha, Hoichoi, STAGE and 2–3 micro-drama apps. For each, record: time from app open to first play, sign-up wall position, plan prices, language options, player controls, TV app quality, download options and app size.
1.6 Set success metrics
• North star: weekly watch time per active viewer.
• Acquisition: install → first play rate (target ≥ 70%), first play → sign-up rate.
• Monetization: trial → paid conversion, ARPU, ad fill rate.
• Retention: D1, D7 and D30 retention, monthly churn, series completion rate.
• Quality: video start time, rebuffering ratio, playback failure rate (Phase 10).
1.7 Information architecture
• Primary navigation (5 items): Home, Movies, Series, Shorts, My Space (My List, Downloads, Continue Watching, Profile). Search sits as an icon on every screen.
• Language is a filter on every catalogue page and a setting per profile, not a buried menu.
• Any title is reachable in ≤ 3 actions from Home (browse or search).
• URL structure for web and deep links: /movie/title-slug, /series/title-slug/season-2/episode-3, /shorts/series-slug/12, /language/marathi.
Phase 2 – Visual design foundations
In a streaming product the artwork is the interface: the UI is dark, quiet and recedes so posters and video carry the color. Keep the three-tier token system from the original playbook (primitive → semantic → component); this phase changes the defaults.
2.1 Color
• Dark mode is the default on every surface; offer a light theme on mobile and web only for browsing screens (never inside the player).
• Use near-black surfaces (#0A0A0F to #1C1C26), never pure #000 except behind full-screen video.
• Show elevation with lighter surfaces: background → surface → surface-raised → overlay.
• One brand accent, used only for the primary action (Play, Subscribe), the progress bar and the focus ring. Everything else is white and grey.
• Text on artwork always sits on a scrim: a bottom or left gradient from 0% to 85% background color, so text keeps 4.5:1 contrast on any poster.
• Semantic roles to add for streaming: --color-progress, --color-progress-track, --color-live (red dot), --color-new (new episode badge), --color-premium (paid tier badge, often gold), --color-rating-bg.
• Never rely on color alone for badges: "New", "Premium" and "Live" always carry text.
2.2 Typography
• Choose one family with full Indic coverage so every language looks like one product. Noto Sans (with Noto Sans Devanagari, Tamil, Telugu, Bengali, Kannada, Malayalam, Gujarati, Gurmukhi, Odia) or a licensed equivalent works well.
• Add one display face for titles and the brand only if it also covers your launch languages; otherwise use the logo as an image and keep one family.
• Indic scripts need more vertical room: line height 1.6–1.8 for body text and 1.3–1.4 for headings, and never clip ascenders or matras with fixed-height containers.
• Scale by device, not just by breakpoint:
Token
Mobile
Web/tablet
TV (10-foot)
--text-caption
12 px
13 px
22 px
--text-body
14–16 px
16 px
28 px
--text-rail-title
16 px
20 px
32 px
--text-title
24 px
32 px
48 px
--text-hero
32 px
48 px
64–72 px
• TV text must be readable from 3 m: body never under 24 px at 1080p, and no thin weights.
2.3 Artwork system (the most important visual asset)
Define every artwork format up front and require it from every content partner before a title goes live.
Asset
Ratio
Minimum size
Used on
Poster (portrait)
2:3
1000 × 1500 px
Rails, search results, mobile grids
Landscape tile
16:9
1920 × 1080 px
TV rails, Continue Watching, episode cards
Hero / billboard
16:9 and 21:9
3840 × 2160 px
Home hero, title detail background
Vertical cover
9:16
1080 × 1920 px
Shorts, mobile hero, social sharing
Title treatment (logo)
Transparent PNG/SVG
1200 px wide
Over hero art and in the player
Square
1:1
1000 × 1000 px
Watch-together, notifications, small tiles
Episode still
16:9
1280 × 720 px
Episode list
• Mark safe zones on every template: keep faces and title text out of the left 40% of hero art (where the UI text sits) and out of the bottom 25% (where controls sit).
• Localize artwork: title treatments in each language's script, and per-language posters where the cast or market differs.
• Plan 3–6 artwork variants per major title so personalization can test which one gets more plays (Phase 6).
• No text baked into poster art except the title treatment; badges and ratings are added by the UI.
2.4 Spacing, radius, elevation and icons
• Keep the 8-point spacing scale. On TV, multiply spacing by 1.5 and keep a 5% safe margin on every edge (overscan).
• Radius: soft (8–12 px) for tiles and buttons is the modern streaming norm; pick one and keep it everywhere.
• Use one icon family (e.g. Lucide or Phosphor) and add a custom set for player icons: play, pause, skip 10 s, next episode, audio and subtitles, cast, picture-in-picture, download, data saver.
2.5 Motion personality
• Tiles scale to 1.05–1.08 on hover or focus with a soft shadow; the hero cross-fades between titles.
• Keep the motion tokens from the original playbook and add --duration-focus: 150ms for TV focus moves, which must feel instant.
Phase 3 – Layout and multi-screen design
Design each screen for four contexts: phone in hand, laptop on a desk, tablet on a lap and TV across the room. Build mobile first for India, but validate every key flow on TV before sign-off, because the TV remote is the hardest input.
3.1 Device and platform matrix
Surface
Platforms to ship
Input
Layout notes
Phone
Android (from Android 8, 2 GB RAM), iOS
Touch
Portrait browsing, landscape and vertical playback, bottom tab bar
Tablet
Android, iPadOS
Touch, keyboard
Two-column detail page, side-by-side episode list
Web
Chrome, Safari, Edge, Firefox
Mouse, keyboard
Hover previews, keyboard shortcuts in the player
Connected TV
Android TV / Google TV, Samsung Tizen, LG webOS, Fire TV, Apple tvOS
Remote (D-pad), voice
10-foot UI, focus-driven, 5% overscan margin
Casting
Chromecast, AirPlay
Phone as remote
Phone shows a remote screen while the TV plays
3.2 Breakpoints
Keep the original breakpoints (0, 640, 768, 1024, 1280, 1536 px) and add a TV layout at 1920 × 1080 designed on a 1920-wide canvas and scaled to 720p and 4K. Tiles per row in a rail: 2.3 on phone (the partial tile signals scroll), 4–5 on tablet, 5–7 on web, 5–6 on TV.
3.3 The 10-foot TV interface
• Focus is the cursor. Exactly one element is focused at all times, shown by a scale-up plus a 3–4 px white or accent ring. Never let focus disappear.
• Spatial navigation: arrows move to the nearest item in that direction; up and down move between rails; left from the first tile opens the side navigation.
• Focus memory: returning to a rail restores the last focused tile; Back from a title page returns to the exact tile you came from.
• Back button rules: Back closes overlays first, then leaves the screen, then returns to Home; from Home it asks before exiting the app.
• Long lists: rails scroll so the focused tile stays in a fixed column (usually the second), which keeps the eye still.
• Text input is painful: offer voice search, a phone-based sign-in (QR code or a short code at a URL) and recent searches.
• Performance budget: focus moves respond in under 100 ms even on low-end TVs; preload artwork for the next rail.
3.4 Screen anatomy for key templates
Home
1.  Top or side navigation, profile avatar, search.
2.  Hero billboard: one featured title with a muted autoplay trailer (after 2–3 s, never with sound), title treatment, a one-line hook, Play (primary) and My List.
3.  Continue Watching rail (first rail for returning viewers).
4.  Personalized rails (Phase 6), language rails, "Top 10 in India today", new releases, Shorts rail.
5.  Genre and language entry points.
Title detail (movie or series)
1.  Hero art with title treatment, year, rating badge, runtime or seasons, languages available.
2.  Primary action: Play / Resume S2:E4 / Rent for ₹X / Subscribe to watch. One primary action only.
3.  Secondary: trailer, My List, download, share, rate.
4.  Synopsis (3 lines, expandable), cast and crew, content advisory.
5.  Season picker and episode list with progress bars.
6.  More like this; story-world extras (shorts, behind the scenes).
Player: see Phase 5.
Search: a search field, voice input, trending searches, recent searches, results grouped by titles, people and genres, plus a "no results" state that suggests close matches.
Shorts (vertical feed): full-screen 9:16 video, swipe up for the next episode, the series title and episode number always visible, a "Watch full series" link, and save, share and episode list buttons on the right edge.
Downloads: storage used and free, per-title quality, expiry dates, and a Smart Downloads toggle.
Profile picker: up to 5–6 profiles, a kids profile with a distinct look, and an optional PIN lock per profile.
Plans / paywall: see Phase 11.
3.5 Navigation patterns
• Phone: bottom tab bar with 4–5 items (Home, Shorts, Search, Downloads, My Space).
• Web and tablet: top navigation that turns solid when scrolled.
• TV: a collapsible left rail of icons that expands with labels when focused.
• Kids profile: a simplified navigation with large tiles and no search by default.
Phase 4 – Component library for streaming
Build the platform from one shared library that has a phone, web and TV variant of every component. All component states from the original playbook still apply; on TV, "focused" replaces "hover" and is the most important state.
4.1 Streaming-specific states
Every title tile, button and screen must handle these states in addition to default, hover, focus, active, disabled, loading, error and success.
State
Visual and behavior rule
Focused (TV)
Scale 1.05–1.08, 3–4 px ring, metadata revealed below or beside the tile
In progress
Thin progress bar along the bottom edge of the tile
Watched
Check mark, and the title moves out of Continue Watching
New episode
"New episode" text badge, top-left
Premium / locked
"Premium" or lock badge; tapping opens the plan sheet, not an error
Rent
Price badge ("₹79") and rental window shown on the detail page
Coming soon
Release date, "Remind me" button instead of Play
Leaving soon
"Leaving 31 Dec" text badge
Not available in your region
Greyed tile with a plain reason; never a dead tap
Kids locked
Hidden in kids profiles; behind a PIN in adult profiles if rated above the profile limit
Downloaded / downloading
Device icon with progress ring; "Expires in 2 days" when relevant
Skeleton
Grey tile blocks at exact final size while artwork loads
4.2 Title tile (card)
• Variants: portrait poster, landscape, Continue Watching (with progress and "S2:E4 · 12 min left"), Top 10 (with a large rank number), vertical short, episode card.
• Fixed ratio and size per variant so rails never jump; artwork loads with a dominant-color placeholder.
• Web hover and TV focus may expand the tile into a preview (muted clip after 1 s, rating, genres, Play and My List). Never on phones.
• The whole tile is one link with an accessible name of "[Title], [year], [rating]".
4.3 Rail (horizontal row)
• Title on the left (sentence case, 1 line), optional "See all" link on the right.
• Touch: momentum scroll with a partial tile visible. Web: arrow buttons appear on hover and keyboard focus. TV: focus-driven scroll.
• Lazy-load rails as they approach the viewport; render a skeleton rail first.
• An empty personalized rail is hidden, never shown empty.
4.4 Hero billboard
• One title per view; if rotating, rotate only on user action or with a visible pause control and a minimum of 8 s per title.
• Trailer autoplay is muted, waits 2–3 s, stops when scrolled away, and respects reduced-motion and data-saver settings (show a still instead).
4.5 Buttons and actions
• Primary: Play / Resume / Subscribe. One per view, accent filled, with a play icon.
• Secondary: My List (toggles to "Added" with a check), Download, Trailer, Share, Rate (thumbs up, down, or "love").
• Touch targets at least 48 × 48 px on phones; TV buttons at least 64 px tall.
4.6 Episode list and season picker
• Each episode: still, number and title, runtime, 2-line synopsis, progress bar, download button.
• Season picker as a dropdown on phone, tabs on web, and a focusable list on TV.
• The next unwatched episode is pre-selected and scrolled into view.
4.7 Ratings and advisories
• Age rating badge (U, U/A 7+, U/A 13+, U/A 16+, A in India; local ratings elsewhere) on every detail page and at the start of playback.
• Content descriptors in words (e.g. "Violence, strong language") shown at play start for 5–8 s.
4.8 Overlays, sheets and feedback
• Bottom sheets on phone for plans, audio/subtitle choice, download quality and sharing.
• Toasts for "Added to My List", "Download complete" and "Reminder set".
• Inline banners for offline, payment failed and account on hold.
• Never block the first play with a modal; ask for ratings, notifications or upgrades after the viewer has watched something.
4.9 Documentation
Document every component in Storybook (web), a matching Figma library, and native equivalents (Jetpack Compose for Android and Android TV, SwiftUI for iOS and tvOS). Each entry lists variants per device, all states, focus behavior and accessibility notes.
Phase 5 – Video player, interaction and motion
The player is where viewers spend most of their time, so it gets the most design and testing effort. It must start fast, stay out of the way, and never lose the viewer's place.
5.1 Player controls
Zone
Controls
Top bar
Back, title and episode ("S2:E4 · The Return"), cast, report a problem
Centre
Play/pause, skip back 10 s, skip forward 10 s
Bottom
Scrubber with thumbnail previews and chapter marks, elapsed and remaining time
Bottom right
Audio and subtitles, quality / data saver, playback speed, episodes, next episode, full screen, picture-in-picture
• Controls auto-hide after 3 s of no input and reappear on any tap, mouse move or remote press.
• Show the age rating and content descriptors for 5–8 s at the start.
• Remember the viewer's audio language, subtitle language, subtitle style and speed per profile.
5.2 Gestures, keys and remote
• Phone: double-tap left/right to skip 10 s; swipe up/down on the left for brightness and on the right for volume; pinch to fill or fit the screen; lock-screen button to prevent accidental touches.
• Web keyboard: Space or K play/pause, ←/→ skip 10 s, ↑/↓ volume, F full screen, M mute, C subtitles, Shift+N next episode. Show these in a "?" overlay.
• TV remote: OK play/pause, left/right scrub in 10 s steps (holding speeds up), up shows controls, down opens episodes and audio options, Back exits the player to the title page.
5.3 Binge features
• Skip intro and Skip recap buttons appear during marked segments for their full length and get focus automatically on TV.
• Next episode card appears at the end credits with a 10–15 s countdown; the viewer can cancel. Stop autoplay after 3 episodes in a row without input and ask "Still watching?" to protect data and battery.
• Post-play for films: credits shrink to a corner, with 2–3 recommendations and a rate prompt.
• Resume anywhere: playback position syncs across devices within 10 s; a title counts as watched at 95% or when credits start.
5.4 Player states (design all of them)
State
What the viewer sees
Starting
Poster frame with a spinner after 300 ms; never a black screen
Buffering
Spinner over the last frame; after 5 s, a hint to lower quality
Quality drop
No message; adapt silently (Phase 9)
Offline mid-play
Keep playing the buffer, then "You're offline. Downloaded titles still play." with a Downloads link
Playback error
Plain message, Retry button, and an error code in small text for support
Concurrent stream limit
"Your plan allows 2 screens at once" with options to stop another screen or upgrade
Region or rights blocked
Plain reason and suggestions of similar titles available
Parental lock
PIN entry before playback
Ad break (AVOD)
Ad counter ("Ad 1 of 2 · 0:15"), Skip when allowed; the scrubber shows ad markers
Casting
Phone shows a remote with artwork; the TV shows the video
5.5 Motion and microinteractions
• Use the original motion tokens. Player controls fade in 150 ms and out 250 ms.
• My List: the plus icon turns into a check with a small spring.
• Download: the icon fills as a progress ring and ends with a check.
• Thumbs up/down: icon fills and the tile briefly confirms "We'll show you more like this."
• Under reduced motion: no autoplay previews, no hero cross-fades, and tile focus changes ring only, with no scale.
Phase 6 – Discovery, personalization and recommendations
The goal is that a viewer finds something to play within 60 seconds of opening the app; if they scroll longer, they leave. Personalization does most of that work, and the UI makes it feel effortless.
6.1 Onboarding that seeds personalization
• Ask 2 questions at most before the first play: preferred languages (multi-select) and 3+ titles or genres they like. Both are skippable.
• Let guests watch a free title or a short before signing up; ask for a phone number or Google/Apple sign-in at the first meaningful moment (second play, download, My List).
• Phone number with OTP is the main sign-in in India; offer email and social sign-in as alternatives.
6.2 Home page personalization
• Order rails per viewer: Continue Watching → "Because you watched X" → language-preferred rails → trending → genres.
• Personalize the artwork, not just the order: show the poster variant each viewer is most likely to click (e.g. action still vs. romance still for the same film).
• Keep 20–30% of each home page for discovery outside the viewer's habits, so the feed does not narrow.
• Each profile has its own history and recommendations; kids profiles never receive adult signals.
6.3 Recommendation system (build in stages)
1.  Launch: editorial rails plus simple rules (popular in your language, trending in your state, new this week).
2.  Month 3+: collaborative filtering and content-based similarity using watch time, completion and ratings.
3.  Scale: a two-stage system (candidate generation, then ranking) with real-time signals such as time of day, device and session length.
• Signals to collect: plays, watch time, completion, skips in the first 2 minutes, searches, My List adds, ratings, artwork clicks.
• Show "Why you're seeing this" on rails, and let viewers remove a title from history.
• Measure recommendations by plays per session and watch time, not by clicks alone.
6.4 Search
• Search as you type after 2 characters, debounced 250 ms, with typo tolerance and transliteration ("dosti", "दोस्ती" and "dostii" all match).
• Index titles, cast, crew, characters, genres, moods, languages, song names and dialogue lines.
• Voice search on phone and TV, in English and Indian languages.
• When a title is not in the catalogue, show close alternatives and a "Request this title" option (useful demand data).
6.5 Browse and editorial
• Language pages, genre pages and mood collections ("Feel-good family films", "Edge-of-seat thrillers").
• "Top 10 in India today" and "Top 10 in your language" rails, updated daily.
• A release calendar with "Remind me" for upcoming titles.
• Editors control 2–3 rails on Home for launches and festivals (Diwali, Eid, Pongal, Onam, Durga Puja).
6.6 Notifications
• Permission is asked only after the viewer adds a title to My List or sets a reminder.
• Types: new episode of a followed series, reminder for a release, download complete, expiring rental.
• Maximum 3–4 marketing notifications a week, each with a deep link that plays or opens the exact title.
Phase 7 – Regional reach: languages, dubbing and low-bandwidth design
Reach in India is decided by three things: the viewer's language, the viewer's phone and the viewer's data plan. Design for all three from day one, and the same choices also serve the diaspora abroad.
7.1 Interface localization
• Launch the UI in English plus at least 10 Indian languages: Hindi, Bengali, Marathi, Telugu, Tamil, Gujarati, Kannada, Malayalam, Odia and Punjabi. Add Urdu with right-to-left layout if you target Urdu speakers.
• The app language is chosen on first open, defaults to the phone's language, and can be changed in 2 taps.
• Use a translation management system with keys, context screenshots and plural rules; never hard-code strings.
• Test every screen with the longest language (Malayalam and Tamil strings often run much longer than English) and with large system font sizes.
• Format numbers, dates and currency with Intl per locale (₹1,49,000 in India, 149,000 elsewhere).
7.2 Content localization
• Each title carries metadata (title, synopsis, cast names) in every launch language, written by a native speaker.
• Audio tracks: original language plus dubs where rights allow; show "Available in 6 languages" on the detail page.
• Subtitles in at least English, Hindi and the original language; add more for top titles.
• Use AI-assisted dubbing and subtitling to scale, but require native-speaker review before publishing, and label machine-generated subtitles if they ship unreviewed.
• Follow subtitle style rules: maximum 2 lines, about 42 characters per line for Latin scripts (fewer for Indic scripts), 17–20 characters per second reading speed, and a minimum display time of 1 s.
7.3 Low-end devices
• Target devices: Android 8+, 2 GB RAM, 16 GB storage, 720p screens. Keep a few such phones in the test lab.
• Android app size under 30 MB on install; ship features and language packs as on-demand modules.
• Keep memory under control: recycle tiles in rails, decode artwork at display size, and cap the image cache.
• Offer a Progressive Web App or lite mode for people who will not install another app.
7.4 Low bandwidth and data cost
• The lowest video quality rung plays smoothly at about 250–400 kbps (Phase 9).
• Quality choices are shown in plain words with data use per hour: Data saver, Standard, High, Best (Phase 5).
• Artwork is served in AVIF/WebP at device size; Home should load in under 500 KB of images on mobile data.
• Downloads: choose quality per download, download on Wi-Fi only by default, resume interrupted downloads, and show the expiry date.
• Cache Home and title metadata so the app opens and shows downloaded titles with no network.
7.5 Distribution and growth for reach
• Social-first discovery: auto-generate vertical clips and trailers for Instagram, YouTube Shorts and WhatsApp with a deep link that opens the exact scene or episode.
• Share links open the app if installed, or a fast web player page with a free preview if not.
• Partnerships: telecom bundles, smart TV preinstalls and remote buttons, and aggregator apps.
• Diaspora: geo-specific catalogues, local currency pricing, and app store presence in the US, UK, UAE, Canada, Australia and Singapore.
Phase 8 – Accessibility for video
All of Phase 7 of the original playbook (WCAG 2.2 AA) applies to the app and web interface. Streaming adds three more duties: accessible media, an accessible player and accessible TV navigation.
8.1 Accessible media
• Captions (closed captions / SDH) for every title, including sound cues ("[door slams]") and speaker labels, not just dialogue subtitles.
• Audio description tracks for all originals and top licensed titles, selectable from the audio menu and labelled "Audio description".
• Caption styling options: text size (at least 3 sizes), color, background opacity and font, saved per profile, following the platform's system caption settings where available.
• No flashing hazards: check originals for more than 3 flashes per second and add a photosensitivity warning where content cannot be changed.
• Provide transcripts for trailers and extras on the web.
8.2 Accessible player
• Every control is a real button with an accessible name ("Skip forward 10 seconds", "Subtitles: English").
• The scrubber is a slider with value text ("12 minutes 30 seconds of 48 minutes").
• Announce state changes through a live region: "Paused", "Subtitles off", "Next episode in 10 seconds".
• Controls stay visible while a screen reader or keyboard user is focused on them; auto-hide never takes focus away.
• Autoplay of previews and next episodes can be turned off in settings.
8.3 Screen readers and TV
• Test with TalkBack (Android and Android TV), VoiceOver (iOS, tvOS and macOS Safari), NVDA (web) and the TV makers' screen readers (Samsung Voice Guide, LG Audio Guidance).
• On TV, focus changes speak the tile's name, rating and position ("Title, U/A 13+, 3 of 20").
• Tiles announce progress ("Resume, 12 minutes left") and badges ("New episode").
8.4 Cognitive and motor access
• Keep the sign-up and payment flows short; never time out a form while someone is typing.
• Offer a simplified "easy mode" layout with larger tiles for older viewers and kids.
• Touch targets at least 48 px on phones; on TV, no action requires pressing two buttons together.
8.5 Legal context
Accessibility is required for broadcasters and OTT services in several markets (for example the European Accessibility Act in the EU and the Rights of Persons with Disabilities Act and its accessibility guidelines in India). Confirm the current obligations for each launch market with counsel.
Phase 9 – Streaming architecture and front-end engineering
Buy the hard, solved parts (encoding, DRM, CDN, player SDKs) from proven vendors and spend engineering time on what makes the product unique: discovery, the player experience and the TV apps. A video request passes through the chain below on every play.
9.1 Video pipeline
1.  Ingest: mezzanine files (ProRes or high-bitrate H.264/HEVC), audio stems per language, subtitle files, artwork and metadata from the content management system.
2.  QC: automated checks for black frames, audio sync, loudness to one delivery standard (e.g. EBU R128 at -23 LUFS or ATSC A/85 at -24 LKFS) and subtitle timing.
3.  Encode: per-title (content-aware) encoding into an adaptive bitrate ladder in H.264 for reach, plus HEVC and AV1 for efficiency on devices that support them.
4.  Package: CMAF segments (2–6 s) served as both HLS and DASH from one set of files.
5.  Protect: multi-DRM — Widevine (Android, Chrome, Android TV), FairPlay (Apple), PlayReady (Windows, many smart TVs) — with short-lived license tokens tied to the viewer's entitlement.
6.  Deliver: an origin with origin shield, plus 2 or more CDNs with real-time switching based on quality data.
7.  Play: native player on each platform with adaptive bitrate (ABR), DRM and analytics built in.
9.2 Starting bitrate ladder (tune per title)
Rung
Resolution
Approx. H.264 bitrate
Notes
1
256 × 144 or 426 × 240
250–400 kbps
Data saver and weak networks
2
640 × 360
600–800 kbps
Default start on mobile data
3
854 × 480
1.0–1.5 Mbps
Standard on phones
4
1280 × 720
2.0–3.0 Mbps
High on phones, start on TV
5
1920 × 1080
4.5–6.0 Mbps
Best on phones, standard on TV
6
3840 × 2160 (HEVC/AV1, HDR10 or Dolby Vision)
12–16 Mbps
Premium tier on 4K TVs
These values are a common starting point, not a standard; per-title encoding lowers them for simple scenes such as animation and raises them for grain-heavy films.
9.3 Live streaming (if you add live events or premieres)
• Low-latency HLS or DASH with 2–5 s latency for watch parties and live events.
• A clear "LIVE" badge, a "Jump to live" button, and DVR (rewind) for at least 2 hours.
9.4 Recommended stack
Need
Recommended choice
Alternatives
Web app
Next.js + TypeScript, Shaka Player
hls.js / dash.js, commercial players (Bitmovin, THEOplayer)
Android and Android TV
Kotlin, Jetpack Compose (and Compose for TV), Media3 ExoPlayer
Commercial player SDKs
iOS, iPadOS, tvOS
Swift, SwiftUI, AVPlayer
Commercial player SDKs
Samsung Tizen, LG webOS
Web app built with a TV-optimized framework (e.g. Lightning JS) or a lean React app
Vendor TV SDKs
Cross-platform option
React Native (with react-native-tvos) or Flutter
Separate native apps (best quality, highest cost)
Encoding and packaging
Cloud media services (AWS Elemental, Google Transcoder) or specialist vendors
Self-hosted FFmpeg + Shaka Packager pipeline
DRM
Multi-DRM service provider (one API for all three DRMs)
Direct integration with each DRM
Ads (AVOD)
Server-side ad insertion (SSAI) such as AWS MediaTailor or Google DAI
Client-side ads (blocked more often, worse UX)
Video analytics
Mux Data, Conviva or NPAW
Own pipeline on top of player events
Catalogue and CMS
Headless CMS or a media asset management system with rights and windows
Custom admin built in-house
9.5 Backend services
• Catalogue service: titles, seasons, episodes, artwork variants, languages, ratings, availability windows per region.
• Identity and profiles: phone OTP and social sign-in, device registration, profile PINs, TV sign-in by code or QR.
• Entitlement service: decides if this viewer, on this device, in this region, may play this title right now (plan, rental, rights window, concurrent streams).
• Playback API: returns the manifest URL, DRM license token, audio/subtitle tracks, skip-intro markers and ad configuration in one call.
• Progress and history: writes positions every 10–30 s and on pause; syncs across devices.
• Recommendations and search: Phase 6.
• Payments and subscriptions: Phase 11.
• Event pipeline: player and app events into a data warehouse for analytics and personalization.
9.6 Front-end engineering rules
• Server-render title and language pages on web so they are indexable and share-ready (SEO is in Phase 11).
• Use the original playbook's rules for TypeScript, component architecture and state management.
• Start the player early: prefetch the manifest and license when the viewer lands on a title page, and preload the first segments when they focus Play.
• One shared design-token source exported to CSS variables, Android resources and Swift constants (Style Dictionary or Tokens Studio).
Phase 10 – Quality of experience and performance
Viewers judge a streaming service by how fast video starts and whether it stalls, so these numbers are product goals, not engineering details. Measure them per device, region, network type and CDN, and fail a release that makes them worse.
10.1 Targets (75th percentile unless stated)
Metric
Target
What it measures
Video start time (VST)
≤ 2 s on 4G/Wi-Fi, ≤ 4 s on 3G-like networks
Press Play → first frame
Rebuffering ratio
< 0.5% of watch time
Time stalled ÷ time watched
Video playback failures (VPF)
< 0.5% of attempts
Plays that error before or during playback
Exits before video start (EBVS)
< 3% of attempts
Viewers who gave up waiting
Average bitrate
Rising quarter on quarter per device class
Picture quality actually delivered
App launch to interactive
≤ 2 s on mid-range Android, ≤ 4 s on 2 GB phones
Cold start to usable Home
TV focus response
≤ 100 ms
Remote press → focus moves
Crash-free sessions
≥ 99.8%
App stability
Web Core Web Vitals
LCP ≤ 2.5 s, INP ≤ 200 ms, CLS ≤ 0.1
Web pages outside the player
10.2 Techniques that move the numbers
• Start playback at a lower rung and step up quickly; tune the ABR algorithm per device class.
• Prefetch manifests, DRM licenses and the first 1–2 segments for the likely next play (the focused tile, the next episode).
• Use multi-CDN switching on real playback data, and peer with Indian ISPs or use CDNs with strong Indian edge presence.
• Keep segment sizes short (2–4 s) for faster start; longer segments only for 4K where efficiency matters more.
• Cache artwork aggressively and request it at the exact display size.
• Defer every non-essential SDK (ads, analytics, chat) until after the first frame.
10.3 Monitoring and operations
• Real-time QoE dashboards from player analytics, broken down by device, app version, region, ISP and CDN.
• Alerts when VPF or rebuffering crosses thresholds for any large segment, with an on-call rotation.
• Extra capacity planning and load tests before big premieres and live events; rehearse a 5–10× traffic spike.
• A public status page and an in-app banner for incidents.
Phase 11 – Monetization, payments, growth and SEO
Revenue comes from making it easy to start paying, easy to keep paying and honest to stop. Every paywall appears after the viewer has seen value, never before the first play.
11.1 Plans and the paywall
• Offer 3 plans at most on one screen (for example Mobile, Super, Premium), plus a free tier with ads if you run a hybrid model.
• Each plan card shows: price including GST, billing period, screens at once, video quality, devices, downloads and whether ads are included.
• Highlight one recommended plan, show the yearly saving in rupees, and put "Cancel anytime" under the button.
• Sachet options for price-sensitive viewers: 1-day, 7-day or per-episode passes, and coin packs for micro-series.
• Rentals (TVOD) show price, quality, the time to start (e.g. 30 days) and the time to finish once started (e.g. 48 hours) before payment.
11.2 Payments in India and abroad
• Support UPI AutoPay, cards, net banking, wallets, carrier billing and app-store billing; show UPI first on Android in India.
• UPI AutoPay and card e-mandates in India: the viewer authenticates once at sign-up, later renewals up to ₹15,000 run without an OTP, and a pre-debit notice is sent at least 24 hours before each charge (Zoho Payments summary of the RBI framework). Design the reminder message and an in-app "Next charge on" line.
• Create new UPI mandates through intent or QR flows; UPI Collect can no longer create new mandates on Android or desktop since 28 February 2026 (Cashfree docs).
• App-store billing rules in India have been under legal challenge for years; check Google Play and Apple's current India policies and fees before launch and again every quarter.
• Abroad: local currency, cards, Apple Pay / Google Pay and PayPal; geo-price each market.
• Payment failure: a grace period of 3–7 days with continued access, clear "Update payment" banners and automatic retries.
11.3 Retention and honest cancellation
• Cancel from Account in 2–3 taps, the same effort as subscribing. Offer a pause (1–3 months) or a cheaper plan once, then let the viewer go.
• Send a renewal reminder before yearly plans renew.
• Win back with new-season alerts, not guilt messages.
• Household sharing: limit concurrent streams by plan and offer paid extra members; never lock out a family member mid-film.
11.4 Ads (AVOD and hybrid tiers)
• Use server-side ad insertion so ads play smoothly and cannot be blocked easily.
• Ad load guidance: a short pre-roll and natural mid-roll breaks at scene changes; show the countdown and the number of ads.
• Frequency caps per viewer and competitive separation per break.
• Kids profiles get no behavioral targeting and only child-appropriate ads.
11.5 Growth loops
• Share-to-watch: every title, episode and scene can be shared as a link with a preview card; recipients get a free first episode.
• Referrals: a free week for both sides when a friend subscribes.
• Social clips: official short clips with subtitles in the viewer's language, posted daily per title.
• Watch together: inviting a friend to a synced session is a natural acquisition channel.
• Partnerships: telecom bundles, TV preinstalls and aggregator listings (Phase 7).
11.6 SEO and app store optimization
• Server-render a public page for every movie, series, episode, actor and language, with a unique title and description in that language.
• Add JSON-LD structured data: Movie, TVSeries, TVEpisode, VideoObject (for trailers), Person, BreadcrumbList and Organization.
• Use hreflang for language versions of each title page and keep URLs readable (/movie/title-slug, /hi/movie/title-slug).
• Trailers on title pages are indexable; full videos stay behind sign-in.
• App store pages: localized screenshots and descriptions for each launch language, and a short preview video.
11.7 Analytics events
Track the funnel end to end: app open, first play, sign-up start and complete, paywall view, plan selected, payment start, success and failure, renewal, cancel, and the reasons given. Track viewing: play, pause, seek, quality change, rebuffer, audio/subtitle change, skip intro, next episode, completion. Respect consent (Phase 12).
Phase 12 – Content rights, compliance, security and privacy
A streaming platform is only as safe as its weakest licence, lock or log. Build rights, age controls, content protection and privacy into the product from the first sprint, and confirm each item below with a media lawyer for every launch market. This section is design and engineering guidance, not legal advice.
12.1 Rights and availability
• Store every licence as data: territories, languages, platforms (mobile, web, TV), start and end dates, exclusivity, download rights, ad rights and holdback windows.
• The entitlement service reads those rights on every play; the catalogue hides or labels titles outside their window automatically.
• Geo-restriction by IP with VPN and proxy detection where licences require it; explain blocks in plain words.
• "Leaving soon" badges 14–30 days before a licence ends; downloaded copies expire with the licence.
• Keep chain-of-title documents, music cue sheets and talent clearances for every original.
12.2 India: Digital Media Ethics Code (IT Rules, 2021)
Under the IT Rules, 2021, OTT publishers self-classify content as U, U/A 7+, U/A 13+, U/A 16+ or A, provide parental locks for U/A 13+ and above, and use reliable age verification for A-rated content (MIB background note). Product requirements that follow:
• Rating and content descriptors on every title page and at the start of playback (Phase 4.7).
• Parental controls: per-profile maturity limit, PIN lock for profiles and titles, and kids profiles that show only U and U/A 7+ content.
• An age check before A-rated content, plus a clear way to set up an adult PIN.
• A three-tier grievance system: a grievance officer based in India, membership of a self-regulatory body, and oversight by the ministry (PRS summary). Build an in-app "Report content" form with tracking, and publish the officer's contact details.
• Track proposals to extend broadcasting law to OTT; the 2026 draft broadcasting rules left OTT out of scope (MediaNews4U), but this may change.
12.3 Privacy (DPDP Act and global laws)
• India's DPDP Rules were notified on 14 November 2025, and most operational duties (notice, security, breach reporting, retention, children's data) apply from May 2027 (Bar & Bench). Build for them now.
• Clear consent notices in the viewer's language, stating each purpose (account, personalization, ads, analytics).
• Children under 18 need verifiable parental consent, and tracking or targeted ads aimed at children are not allowed; design kids profiles and sign-up for this from day one.
• Report breaches to the Data Protection Board and affected users quickly; India requires notice to the Board within 72 hours (India Briefing).
• Give viewers a privacy centre: download my data, delete my account, clear watch history, manage ad personalization.
• Abroad: GDPR (EU/UK), CCPA/CPRA (California) and local laws in each diaspora market.
12.4 Content protection and anti-piracy
• Multi-DRM on every paid stream (Phase 9), with hardware-level security (Widevine L1, FairPlay) required for HD and 4K, and SD only on L3 devices.
• Block screen recording and screenshots on mobile during DRM playback, and HDCP on TV outputs.
• Forensic (session-based) watermarking on premium originals and early releases, so leaks can be traced to an account.
• Tokenized, short-lived playback URLs; limit concurrent streams and registered devices per plan.
• Monitor piracy sites, Telegram channels and social media; send takedowns quickly after each release.
12.5 Application and account security
• All of Phase 10.3 of the original playbook (HTTPS, HSTS, CSP, input sanitization, CSRF, rate limits, secrets management).
• OTP rate limiting and SIM-swap safeguards on phone sign-in; device list with "sign out of all devices".
• Fraud detection for payment abuse, free-trial abuse and credential stuffing.
• Regular penetration tests of apps, APIs and the DRM license flow.
Phase 13 – Testing, QA, launch and operations
Nothing ships until it plays correctly on the real devices your viewers own, on the networks they actually use. Keep all of Phase 11 of the original playbook and add the streaming checks below.
13.1 Automated testing
• Unit and component tests on every platform (Vitest/Jest for web, JUnit and Compose tests for Android, XCTest for Apple).
• End-to-end journeys: install → first play, sign-up → subscribe → play premium title, download → offline play, cast, cancel.
• Playback tests on a device farm: start time, ABR switching, DRM license, audio/subtitle switching, seek, resume across devices.
• Visual regression for every tile state, the player and paywalls in each launch language.
• Accessibility checks (axe for web, Android Accessibility Scanner, Xcode Accessibility Inspector) in CI.
13.2 Manual QA matrix
Area
Test on
Phones
2 GB RAM Android, mid-range Android, flagship Android, older and newest iPhone
TVs
Android TV / Google TV stick, Samsung Tizen (2 model years), LG webOS (2 model years), Fire TV, Apple TV
Web
Latest 2 versions of Chrome, Safari, Edge and Firefox on desktop and mobile
Networks
Wi-Fi, 5G, 4G, throttled 3G profile (~750 kbps), flaky network, offline, network switch mid-play
Inputs
Touch, mouse, keyboard only, TV remote, voice, screen reader
Languages
Every launch language, longest strings, Indic scripts, RTL if supported
Content edge cases
3-hour film, 100-episode series, title with 8 audio tracks, missing artwork, expired licence, A-rated title on a kids profile
Billing
Each payment method, failed renewal, grace period, plan change, refund, cancel
13.3 Usability and beta testing
• Test with 5–8 target viewers per round, in homes for TV sessions. Give tasks such as "Find a Tamil comedy under 2 hours and start it with English subtitles."
• Run a closed beta (1,000–5,000 viewers across regions) for 4–6 weeks to collect real QoE data before public launch.
• Measure task success, time to first play and satisfaction (SUS).
13.4 Launch plan
1.  MVP (months 0–6): Android, web and Android TV; 2–4 languages; 300–500 titles plus a few originals; SVOD + free tier; downloads; core player features.
2.  Expansion (months 6–12): iOS, Tizen, webOS, Fire TV, tvOS; 10+ UI languages; personalization v2; micro-series; watch together.
3.  Scale (year 2): live events and premieres, 4K HDR, international catalogues, creator portal, advanced ads.
13.5 Pre-launch checklist (streaming additions)
[ ] Video start time, rebuffering and failure targets met on the device and network matrix
[ ] DRM working on every platform, with HD/4K limited to secure devices
[ ] Rights and geo-rules enforced; expired titles hidden; downloads expire correctly
[ ] Ratings, descriptors, parental PIN, kids profile and A-rated age check working
[ ] Grievance officer details published and the content report form working
[ ] Subtitles on every title; audio description on originals; caption styling works
[ ] All payment methods, mandates, pre-debit notices, grace periods and cancellation tested
[ ] Privacy notices in every launch language; consent and privacy centre working
[ ] TV apps pass each store's certification (Google, Samsung, LG, Amazon, Apple)
[ ] Multi-CDN failover and load test for 5–10× expected launch traffic passed
[ ] QoE dashboards, alerts, on-call rota and status page live
[ ] App store listings, screenshots and preview videos in every launch language
13.6 After launch
• Daily for the first month: QoE dashboard, crash rate, payment failures, top support tickets.
• Weekly: funnel from install to paid, D7 retention, top searches with no results (catalogue gaps).
• Monthly: content performance (completion rate and cost per watch hour per title), churn reasons, recommendation quality.
• Quarterly: accessibility and security audits, rights renewals pipeline, design system review.
Appendix
A. Master prompt for an AI coding or design assistant
Paste this into the project instructions, then describe the screen or feature you want.
You are a senior product designer and senior engineer building a production-ready movies and web-series streaming (OTT) platform for India and global audiences.

Always:
1. Start from the viewer's goal: get from app open to video playing in 3 taps or fewer. One primary action per screen (Play, Resume, Subscribe).
2. Design dark-first and artwork-led. Use design tokens for every color, size, space, radius and motion value. Text over artwork always sits on a scrim with 4.5:1 contrast.
3. Design every screen for phone, web, tablet and 10-foot TV. On TV: exactly one focused element at all times, D-pad spatial navigation, focus memory, Back closes overlays first, 5% overscan margin, body text >= 24px.
4. Build every state: default, hover, focus, active, disabled, loading (skeletons), empty, error, offline, buffering, in-progress, watched, premium-locked, region-blocked, kids-locked, downloaded.
5. Player: auto-hiding controls, skip 10s, scrubber with thumbnails, audio/subtitle/quality/speed menus, skip intro/recap, next-episode countdown, resume across devices, PiP and casting, plain-language error states with Retry.
6. Localize: UI strings from translation keys, Indic-script-safe typography (line height 1.6+ for body), Intl formatting, longest-language testing, RTL-ready layouts.
7. Meet WCAG 2.2 AA plus media accessibility: captions/SDH, audio description tracks, caption styling, accessible player controls with live announcements, 48px touch targets.
8. Performance: video start <= 2s on 4G, rebuffering < 0.5%, app interactive <= 2s on mid-range Android, TV focus moves <= 100ms, images at display size in AVIF/WebP, defer non-essential SDKs until after first frame.
9. Compliance: show age rating (U, U/A 7+, U/A 13+, U/A 16+, A) and content descriptors; parental PIN and kids profiles; consent-based analytics; no tracking of children.
10. Write clean, typed, componentized code with no console errors; keep business logic out of UI components.

Never: autoplay trailers with sound, block the first play with a sign-up wall or modal, hide the cancel option, use dark patterns, bake text into poster art, use more than one primary action per view, or let TV focus disappear.

Before finishing, check: phone 360px, web 1280px and TV 1920x1080 layouts; keyboard and remote navigation; screen reader labels; every state above; and the performance targets. Report anything you could not meet.
B. Starter design tokens (dark-first, CSS)
:root {
  /* Primitive palette */
  --ink-950:#0A0A0F; --ink-900:#111118; --ink-850:#16161F; --ink-800:#1C1C26;
  --ink-700:#2A2A36; --ink-500:#5A5A6B; --ink-300:#A3A3B2; --ink-100:#E6E6EE;
  --white:#FFFFFF;
  --brand-500:#7C3AED; --brand-400:#8B5CF6; /* replace with your brand accent */
  --gold-400:#F5C451; --green-500:#22C55E; --amber-400:#FBBF24; --red-500:#EF4444; --sky-400:#38BDF8;

  /* Semantic colors (dark default) */
  --color-bg:var(--ink-950);
  --color-surface:var(--ink-900);
  --color-surface-raised:var(--ink-850);
  --color-overlay:rgb(10 10 15 / .85);
  --color-border:var(--ink-700);
  --color-text:var(--white);
  --color-text-secondary:var(--ink-300);
  --color-text-muted:var(--ink-500);
  --color-action:var(--brand-500);
  --color-action-hover:var(--brand-400);
  --color-on-action:var(--white);
  --color-focus:var(--white);
  --color-progress:var(--brand-500);
  --color-progress-track:rgb(255 255 255 / .25);
  --color-premium:var(--gold-400);
  --color-live:var(--red-500);
  --color-success:var(--green-500);
  --color-warning:var(--amber-400);
  --color-danger:var(--red-500);
  --color-info:var(--sky-400);
  --scrim-bottom:linear-gradient(to top, var(--color-bg) 0%, rgb(10 10 15 / .6) 40%, transparent 100%);
  --scrim-left:linear-gradient(to right, var(--color-bg) 0%, rgb(10 10 15 / .5) 45%, transparent 75%);

  /* Typography (one family with Indic coverage) */
  --font-sans:"Noto Sans", "Noto Sans Devanagari", "Noto Sans Tamil", "Noto Sans Telugu",
    "Noto Sans Bengali", system-ui, sans-serif;
  --text-caption:.75rem; --text-body:1rem; --text-rail:1.25rem;
  --text-title:clamp(1.5rem, 1.1rem + 1.6vw, 2rem);
  --text-hero:clamp(2rem, 1.2rem + 3vw, 3rem);
  --leading-body:1.65; --leading-heading:1.3;

  /* Spacing (8-pt) */
  --space-1:.25rem; --space-2:.5rem; --space-3:.75rem; --space-4:1rem;
  --space-6:1.5rem; --space-8:2rem; --space-12:3rem; --space-16:4rem;

  /* Tiles */
  --tile-radius:8px; --tile-focus-scale:1.06; --tile-focus-ring:3px;
  --ratio-poster:2/3; --ratio-landscape:16/9; --ratio-vertical:9/16;

  /* Motion */
  --duration-instant:100ms; --duration-focus:150ms; --duration-fast:180ms;
  --duration-base:280ms; --duration-slow:450ms;
  --ease-out:cubic-bezier(.16,1,.3,1); --ease-in:cubic-bezier(.7,0,.84,0);
}

/* 10-foot TV layer */
[data-device="tv"] {
  --text-caption:1.375rem; --text-body:1.75rem; --text-rail:2rem;
  --text-title:3rem; --text-hero:4rem;
  --tile-focus-ring:4px; --safe-margin:5vw;
}

@media (prefers-reduced-motion: reduce) {
  :root { --tile-focus-scale:1; }
  *, *::before, *::after { animation-duration:.01ms !important; transition-duration:.01ms !important; }
}

:focus-visible { outline:var(--tile-focus-ring) solid var(--color-focus); outline-offset:3px; }
The brand accent above is a placeholder; replace it with your own brand color and recheck contrast.
C. Streaming anti-patterns to avoid
Anti-pattern
Why it hurts
Do instead
Sign-up wall before any video
Many first-time users leave before seeing value
Free first episode or short, then sign up
Trailer autoplay with sound
Startles viewers, wastes data
Muted, delayed autoplay with an off switch
Endless scrolling with no decision help
Viewers give up after a minute
Continue Watching first, Top 10, "Because you watched"
Lost TV focus
Remote users are stranded
One focused element always, focus memory
Black screen on play
Feels broken
Poster frame and spinner after 300 ms
Hidden cancel flow
Erodes trust and invites complaints
Cancel in 2–3 taps from Account
One language only
Excludes most of India
10+ UI languages, dubs and subtitles
Same artwork for everyone
Lower click-through
Artwork variants and personalization
Downloads that fail silently
Lost trust on the next trip
Progress, resume, and clear errors
Ads without counters
Viewers feel trapped
Ad count and time shown, natural break points
Rights expiry discovered at play
Dead taps
"Leaving soon" badges and automatic hiding
D. Sources
• Ormax OTT Audience Report 2026, via Hollywood Reporter India
• FICCI-EY 2026: Stories, scale and impact
• Entrepreneur India: India's microdrama market
• Meta and Ormax: Micro Dramas, The India Story
• MIB background note on the IT Rules, 2021
• PRS: IT Rules, 2021 review
• MediaNews4U: 2026 draft broadcasting rules leave OTT out of scope
• Bar & Bench: DPDP Rules, 2025
• India Briefing: DPDP Rules, 2025
• Zoho Payments: UPI mandates for recurring debits
• Cashfree: UPI AutoPay rules
