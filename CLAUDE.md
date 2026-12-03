# Parallel Scripture

Don't co-author wwith me when you giot commit.

A Bible reader and study workspace in the style of YouVersion. Opt-in Compare lays out up to 4 Scripture
panes side by side to compare **the same verse across translations** or **different verses in
one translation**, with one-click cross-references. Single-user, calm/scholarly aesthetic,
keyboard-driven. Full spec in `PROJECT_BRIEF.md` — read it before non-trivial work.

**Primary user:** one pastor preparing sermons, on a laptop. Every core action must be
reachable in **two clicks or fewer**. Optimize for that flow, not for generality.

---

## Stack (what's actually here — don't assume otherwise)

- **Rails 8.1** / **Ruby 3.4.13** / **PostgreSQL** (`pg`).
- **Hotwire**: Turbo + Stimulus. **No SPA, no React.** This is a hard architectural rule.
- **Tailwind v4, CSS-first.** Config lives in `app/assets/stylesheets/application.tailwind.css`
  via `@import "tailwindcss"` + `@theme { ... }`. **There is no `tailwind.config.js`** — do not
  create one. Custom fonts and the warm palette are defined as `@theme` tokens.
  **Two CSS bundles** (`yarn build:css` builds both): `application.css` (entry
  `application.tailwind.css`, every page) and `study.css` (entry `study.tailwind.css`: the
  study/reader + preach console + projector/stage, sermon, shared study, live follow-along,
  remote, What's new — those views set `content_for :stylesheet, "study"`). Same files in the
  same order, except application.css leaves out the preach/projector/console layer and
  study.css leaves out Home/Today/glossary/give/My Media. A file in both lists must keep its
  position relative to the others (cascade). Preach rules other pages need go in
  `preach_shared.css`; `@theme` + the shared rules are in `application_rules.css` (imported
  last by both). The layout link is `data-turbo-track="dynamic"` so Turbo swaps bundles.
- **JS bundling: esbuild** via `yarn build` (`app/javascript/*` → `app/assets/builds/`). Package
  manager is **yarn**.
  `esbuild.config.mjs` code-splits `application.js`: heavy controllers are in `LAZY_CONTROLLERS`
  (`controllers/index.js`) and load on first use (`lib/lazy_controllers.js`); chunks are
  `*-<hash>.digested.js` (Propshaft serves them as-is) and the service worker saves them for
  offline. New big, few-screens controller → add it to `LAZY_CONTROLLERS`.
- **Testing: Minitest** (`test/`, Rails default) + **Capybara** for system tests. **Do NOT add
  RSpec** — stay consistent with the boilerplate.
- Background jobs / cache / cable: **solid_queue / solid_cache / solid_cable** (DB-backed, Rails 8
  defaults). `jbuilder` for JSON. `brakeman` + `rubocop-rails-omakase` for static analysis.

## Dev commands

```bash
bin/dev                       # start web + esbuild watch + tailwind watch (Procfile.dev)
bin/rails db:prepare          # create + migrate
bin/rails test                # run Minitest unit/integration
bin/rails test:system         # Capybara system tests
bin/rails bibles:seed         # seed translations (idempotent — see Phase 1)
bin/rails bibles:seed_refs    # seed TSK cross-references
bin/rubocop                   # lint (omakase)
bin/brakeman                  # security scan
```

When adding a gem, also update `Gemfile.lock` (`bundle install`). When adding JS deps, use yarn.

---

## Architecture rules (non-negotiable)

1. **Hotwire-first.** Anything that feels "live" is a **Turbo Frame + Stimulus**, never a JS
   framework. Concretely:
   - Each pane is a Turbo Frame (`pane_<pane.id>`). Submitting a pane's form re-renders
     **only that frame**.
   - Translation switch = a `<select>` whose `data-action` triggers a small Stimulus controller
     that submits the pane form.
   - Cross-reference panel = a Turbo Frame inside a right slide-over drawer.
   - Notes auto-save = Stimulus controller, **debounced** `PATCH /studies/:id/panes/:id`.
   - Sync-scroll = pure Stimulus, propagates `scrollTop` ratio to sibling panes when toggled on.
2. **Fat models / thin controllers.** Non-trivial logic goes in **service objects** under
   `app/services/` (parsing, seeding). Controllers orchestrate, render frames.
3. **Stimulus controllers stay small and single-purpose.** One responsibility each.
4. **Tailwind for all styling. No inline styles.**
5. **Tests for every service object and every model scope.** Minitest.

## Data model (see brief §5 for exact columns)

Reference data (seeded once, read-mostly): `Translation`, `Book`, `Verse`, `CrossReference`.
User data: `User` (Rails 8 auth), `Study`, `Pane`, `Highlight`.

- `Verse` unique on `(translation_id, book_id, chapter, verse_number)`; index `(book_id, chapter)`.
- `CrossReference` index on `(from_book_id, from_chapter, from_verse)`, ordered by `votes`.
- `Study` holds `pane_count`, `sync_scroll`, `last_opened_at`; `Pane` holds `position`,
  `translation_id`, `reference` string, `notes`.

## Routes (target — see brief §6.2)

```ruby
resources :studies do
  resources :panes, only: [:update]
  post :duplicate, on: :member
end
resources :highlights, only: [:create, :destroy]
get '/verses/lookup',                  to: 'verses#lookup'          # returns a Turbo Frame
get '/verses/:id/cross_references',    to: 'verses#cross_references'
get '/api/translations',               to: 'translations#index'
get '/api/books',                      to: 'books#index'
root 'studies#index'
```

---

## Build phases — work in order, do NOT skip ahead

Each phase is a checkpoint. Don't start a phase until the previous one passes its acceptance check.
Pause for the user's go-ahead at the gate marked **STOP**.

- **Phase 0 — Setup.** Confirm Rails 8 + Postgres boots. Add custom font (Source Serif Pro) + warm
  palette as Tailwind v4 `@theme` tokens in `application.tailwind.css`. Confirm Minitest baseline
  green. Generate Rails 8 auth: `bin/rails generate authentication`.
- **Phase 1 — Data foundation.** Models `Translation/Book/Verse/CrossReference`. Idempotent
  `bibles:seed` (BSB + KJV first). `ReferenceParser` service **with tests written first**. Seed TSK.
  **STOP** and show: (1) seed task output, (2) ReferenceParser tests passing, (3) console lookup of
  John 3:16 across 4 translations.
- **Phase 2 — Single pane.** `Study` + `Pane` (hardcode `user_id = 1` for now). `studies#show` with
  ONE pane loading a verse. Search form + translation dropdown re-render only the pane's Turbo Frame.
  Style: serif body, generous spacing, muted superscript verse numbers.
- **Phase 3 — Multi-pane.** CSS Grid for 1/2/3/4 panes (4 = 2×2, 3 = top-2 + bottom-1 centered).
  Pane-count selector re-renders the grid. Acceptance: 4 independent verses in 4 panes.
- **Phase 4 — Cross-refs + Notes.** Right slide-over drawer (Turbo Frame), TSK refs ordered by
  votes, "Load in pane N" buttons. Per-pane notes textarea with debounced auto-save.
- **Phase 5 — Highlights + Save Study.** `Highlight` model + selection popover (Stimulus on
  `selectionchange`, 4 pastel colors). Studies sidebar (rename, delete, sort by `last_opened_at`).
  Global keyboard-shortcuts Stimulus controller.
- **Phase 6 — Polish + Auth.** Wire Studies to the real authenticated `User`. Sync-scroll. Empty
  states (no studies, empty pane, verse not found). Loading skeletons during frame nav.
- **Phase 7 — Deploy.** Deploy (Kamal is configured), run seeds in prod once, hand login to pastor.

### Keyboard shortcuts (build in MVP, Phase 5)
`Cmd/Ctrl+K` focus active pane's reference input · `1–4` switch active pane · `Cmd/Ctrl+S` save ·
`Cmd/Ctrl+D` duplicate active pane reference into next empty pane · `X` open cross-ref drawer ·
`Esc` close drawer / unfocus.

---

## Gotchas — these cause the most pain (brief §9)

- **Never depend on a live Bible API in production.** All translations are self-hosted in Postgres.
  External APIs (wldeh, bible-api.com, HelloAO) are one-time seed sources only — they go down and
  rate-limit. On-demand API fallback for un-seeded translations is **Phase 2+, not now**.
- **Copyright is real.** Only public-domain translations may be seeded: **KJV, ASV, BSB, WEB**
  (plus Darby/YLT bonus). **NIV/ESV/NLT/NKJV/MSG are copyrighted — never seed them.** Tell the
  pastor upfront so expectations are aligned.
- **Book naming is a swamp.** Use **OSIS codes internally** (`Gen, Exod, …, Rev`) and maintain a
  single alias map. Different translations abbreviate differently (`Ps`/`Psa`, `Song`/`SS`).
- **The reference parser is the heart.** If it misreads input the whole UX feels broken. **Write
  its tests FIRST.** Cover at least: `Jn 3:16`, `jn 3`, `John 3:16-18`, `1 Cor 1:1`, `1cor1:1`,
  `Song 2:1`, `Psalm 23`, `Ps 23`, `romans 5:1`, plus invalid input.
- **Never fetch verse-by-verse.** Load a chapter in one query:
  `Verse.where(translation:, book:, chapter:).order(:verse_number)`. With proper indexing a
  50-verse chapter is <10ms.

## UI feel — modern reader, YouVersion-style (owner's choice, Oct 2026; supersedes the "Ancient Epistle" parchment look)

The owner found the parchment UI cluttered, hard to navigate and bad on phones, and chose a
**YouVersion-like reader**. Phones matter now (pastors and congregants read on them).

- **Layout**: one passage in a centred column (`.rd-column`, ~36rem), app bar on top
  (`studies/_app_bar`: ☰ · brand · [Passage ▾] [Version ▾] · search; Aa / Compare / Preach / More
  from 1024px), floating prev/next chapter, a phone tab bar (Bible · Notes · Plans · More).
  Compare (2–4 panes) is opt-in; studies default to `pane_count` 1.
- **Sheets** (`sheet` controller per sheet, `sheets` on `<body>` turns clicks into a window
  `sheet:open {id, paneId}`): menu, passage picker, versions, reading settings, More. Bottom sheets
  on a phone, centred cards from 768px.
- **Verse tap → action bar** (`verse_select` on `.ps-workspace`, `verse_actions`): highlight,
  note, compare, copy, share, cross-refs, word study, commentary, Rabbi. Word-selection still goes
  through the highlighter's `.ps-hl-popover`.
- **Design tokens** in `app/assets/stylesheets/ui/tokens.css` (`--ui-*`), themes light / dark /
  sepia / auto on `<body data-theme>` (cookie `ps_theme`, rendered server-side). Fonts: Inter (UI),
  Source Serif 4 (Scripture), EB Garamond (sepia theme), Cinzel only for preach/projector.
- **CSS layout**: `ui/*.css` is the modern layer. Reading-mode rules are scoped to
  `.ps-root:not(.is-presenting, .is-output)`, so **preach / projector / stage keep their legacy
  look** (`preach*.css`, `live.css`, `legacy/*`). New chrome is marked `[data-chrome]` and hidden
  while presenting. The contract preach mode relies on is pinned by
  `test/integration/preach_contract_test.rb` — keep it green.
- Icons: inline SVG via `icon(:name)` (`ReaderHelper::ICONS`, drawn after Lucide, ISC).
- Leaving preach mode never ends a live session (no `preach:exit` relay); "End live" does.

## Beyond-MVP features added (by user request)

- **Passage picker** — the passage sheet (`passage_picker` controller, `studies/_passage_sheet`):
  OT/NT tabs, filter, chapter grid, or type a reference; ⌘K / "/" open it. Browsing is client-side
  (chapter counts from `Bible::Canon`), loading reuses the pane's own Turbo Frame form.
- **AI "Find a Verse"** — describe a thought → the LLM returns *references only*, which we validate
  via `ReferenceParser` and load from our DB (`ScriptureSuggester`, now routed through `AiChat`:
  Gemini first, Abacus RouteLLM fail-over — see `app/services/ai_chat.rb` for keys). The LLM
  never supplies verse text — words always come from our vetted public-domain translations. UI:
  `ai_search` Stimulus controller + `studies/_ai_search` / `_ai_results`; endpoint `GET
  /studies/:id/suggest`. Missing key degrades gracefully to a "configure your key" notice.
  The same service powers the preach-mode **AI quick search**: `GET /studies/:id/quick_find`
  (JSON) — the Go box falls back to it when the reference can't be parsed, and lists
  the results (`_quickFind` in `presentation_controller`). **Results (AI and offline keyword)
  always go to Preview** — the row click / Enter previews; only the row's Go live,
  double-click, Shift+Enter, or L / Go live on Preview change the projector.
- **AI answers run in the background** (Nov 2026) — Quick Find, the Rabbi and illustrations never
  hold a Puma thread on a model. The action creates an `AiRequest` (token, user, study, kind, params;
  `AiRequest.start!` reuses an identical one still thinking, never for illustrations) and enqueues
  `AiRequestJob` (queue `ai`; Solid Queue in production, worked by the separate `bin/jobs` service —
  all production jobs now run there too), then answers at once: Quick Find 202 `{pending, poll_url}`,
  the Rabbi / illustration frames `studies/_ai_pending` ("Thinking…", seconds, "still thinking").
  The page polls `GET /studies/:id/ai_requests/:token` (`studies#ai_request`, `lib/ai_poll.js`):
  202 until done, then the old JSON / frame (`AiWork` stores plain data, partials render at poll time).
  Only the asker on a study they can open can read it; past `STALE_AFTER` (3 min) it reports
  `timeout`. Errors show Try again (rabbi controller `pending` target swaps the frame; Go box
  `retryFind`). Illustration slots are reserved by the request and released by the job / timeout.
  Cached Rabbi answers render at once. Tests: `AiRequestJob` runs inline in system tests;
  `AI_JOB_ADAPTER=solid_queue` + `bin/jobs` runs it the production way locally; `OPENAI_ENDPOINT` /
  `OPENAI_IMAGE_ENDPOINT` may point at a local http stand-in (never paid calls in tests).
- **Offline-first preach** — preach mode parses references on the device (`lib/offline/local_pane`,
  JS port of `ReferenceParser`) and renders passages in a downloaded Bible straight from IndexedDB
  into the pane frame (operator *and* projector/stage), saving the reference in the background
  (outbox when offline). Server calls go through `lib/offline/network.js` (2 s timeout; a timeout
  marks the network "slow" for 3 min, shared with the service worker). AI quick find falls back to
  an on-device keyword search after 3 s ("Offline search (keywords)"). Entering preach auto-downloads
  the study's translations for signed-in users; `preach_offline` badge shows "Ready offline".
  **Go live never waits on the disk** (Nov 2026, an operator's "offline projection is slow"): a
  verse in the chapter already presented just moves the highlight (`_showsChapter` →
  `preach:chapter-shown`, no re-render); `store.js` keeps the manifest, download list and last 6
  books in memory (stale-while-revalidate, dropped on any download/removal/new manifest via the
  `ps-library` channel); `highlightsFor` is one ranged read, not one per verse; the queue's device
  copy is written once per burst (`_save` coalesces). `L` right after a reference in the console's
  box goes live (Shift+Enter). Timed in `test/system/offline_projection_speed_test.rb` (15 ms per
  IndexedDB read, key press → operator Live and projector < 250 ms; was ~500 ms).
- **Start presenting offline (Quick Present)** — each user has one `studies.quick_present` study
  (`QuickPresent.ensure!`, `POST /offline/prepare`, unique per user). `lib/offline/ready.js`, on
  any page load when online (once a day, meta `offlinePreparedAt`), makes it, saves its study /
  `?output=1` / `?stage=1` pages, downloads its Bible and saves the 5 most recent studies (none on
  Data Saver). "Present offline" (home, More sheet, /more, Offline Bibles — `quick_present`
  controller) and offline "New study" open `/studies/:id?present=1&saved=1`: the service worker
  serves the saved copy at once (`saved=1`), the presentation controller enters preach with the Go
  box open. `offline_studies` marks lists "Available offline" / "Needs internet to open". Bible
  search runs on the device offline (`search` controller + `keyword_search`). Precache requests
  carry `X-Offline-Precache` so they don't touch `last_opened_at`.
- **Live follow-along ("Go Live")** — congregants follow the pulpit on their phones in real time.
  Operator: "Go Live" in the preach bar (`live` Stimulus controller) creates a `LiveSession`
  (short join code + QR via `rqrcode`) and PATCHes preach state to `/studies/:id/live`; the server
  rebroadcasts over Action Cable (`LiveSessionChannel`, one stream per code). Followers:
  `/live/:code` (public, anonymous — `ApplicationCable::Connection` allows guests) with
  `live_follow` Stimulus controller: emphasised current verse, auto-scroll, "Jump to live" pill,
  ended overlay linking to `/p/:slug/open`. Preach mode emits `preach:state` / `preach:exit`
  window events that the live controller relays; the dual-screen output window
  (`?output=1`, BroadcastChannel) is same-device only and unrelated to cable.
  `LiveSession#passages` (jsonb) logs each chapter preached (`log_passage!`, consecutive dedup);
  the ended overlay fetches `/live/:code/recap` — "tonight's scriptures" with `/p/:slug/open` links.
- **Preach queue ("setlist")** — `SetlistItem` (study-scoped; kind enum scripture/song/thought;
  scripture validates through `ReferenceParser`, song/thought split `body` into stanzas on blank
  lines). **Local-first** (Nov 2026): the `setlist` controller keeps the queue on the device
  (IndexedDB meta `setlist:<study>`), renders it itself and syncs through the outbox
  (`setlist-create/-update/-destroy/-order` ops; items carry a `client_id`, so replays are
  idempotent and URLs may name `tmp-…` ids; `PATCH /studies/:id/setlist/order` takes the whole
  order). On load the frame's `data-items` + device copy + pending ops merge
  (`lib/offline/setlist_state.js`, node-tested). Several references at once are parsed on the
  device. Pictures still upload through the Turbo Frame form. In preach mode the queue docks as
  a column ≥1100px (`is-queue-open`), topped by the operator console (`preview` controller):
  red LIVE · amber PREVIEW (+ Go live, `L`) · NEXT · chapter verse list (`GET /verse_chapter`
  only when the Bible isn't downloaded). Click previews, double-click / Enter-on-preview goes
  live; Go box Shift+Enter previews. What goes live is auto-added (setting, default on).
  A song / thought / slide-deck slide clicked in Preview's list is only **picked** (`.is-picked`,
  the miniature draws it); Go live / L / Enter puts it up at that slide, double-click goes at once
  (Dec 2026 QA). Next / Prev and the Live list still move what is live. Verses picked together in
  the chapter list (Shift / Ctrl+click) queue as ONE item from the row's "+", Preview's "+ Queue"
  or the library's "+ Service": a range → one scripture item, verses apart → one scripture_set.
  Keys: `?` card in preach (`data-preach-keys`). Clicking an item dispatches
  `setlist:present`; the presentation controller chases scriptures or projects **content slides**
  (`is-slide`, `[data-preach-slide]` layer, next/prev walk stanzas). Slides flow to the output
  window (BroadcastChannel `slide` field) and to live followers (`kind=slide` + `slide_*` columns
  on `live_sessions`; the follower page renders stanzas client-side).
- **Song bank** (Nov 2026) — songs carry EasyWorship-style section labels (`[Verse 1]`, `[Chorus]`,
  `Chorus:` …) and an optional `setlist_items.arrangement` ("V1 C V2 C B C"); `SongSheet`
  (Ruby) and `lib/song_sheet.js` (device) turn words + order into slides with the same rules
  (shared cases in `test/fixtures/files/song_sheet_cases.json`). No labels = stanza by stanza as
  before; verses + one chorus = the chorus after every verse. Labels show to the operator/stage,
  never on the projector; live followers get the projected words (`projectedBody`). The built-in
  public-domain hymnal is `config/hymnal.yml` (`Hymnal::HYMNS`, copyright rule + `BLOCKLIST` in
  `app/services/hymnal.rb`). `song_bank` controller = the searchable picker (on-device search over
  the cached `GET /studies/:id/setlist/library`, also saved by "Get ready for Sunday");
  `song_editor` controller = paste/.txt tidy (`lib/song_import.js`), flow line, "Save to my songs"
  (`Song` model, `POST /songs` upsert by title, via the outbox so it works offline).
- **Slide tools** (Nov 2026, phase 2B) — a tool strip in the queue (`studies/_queue_tools`) opens
  self-contained dialogs (`studies/_slide_tools`, one Stimulus controller each, window event
  `queue-tool:open {tool, item?}`; meant to become library tabs later). New `SetlistItem` kinds
  carry structured `data` (jsonb, cleaned by `SlideData`): **scripture_set** (`scripture_set`
  controller — "Col 2:2; Matt 28:19 BSB" → several references, each in its own Bible, on one slide;
  words from the downloaded Bible or `GET /verse_passage`, stored in the item so it projects
  offline; `lib/slides/scripture_set.js` lays out / auto-splits), **presentation**
  (`presentation_import` — PDF via vendored pdf.js `public/vendor/pdfjs-4.10.38/`, or pictures;
  pages are JPEGs in the device's own IndexedDB `ps-slides` (`lib/slides/deck_store.js`), never
  uploaded; the item only holds the deck key + page count) and **seminar** (`seminar_builder` —
  title / points / picture / quote / section layouts, speaker notes, reveal points one by one;
  "Seminar mode" hides the verse-only preach tools and makes the stage a presenter view with notes
  + timer). All three project through the normal slide path as `rich = {type, data}`
  (`lib/slides/rich_slides.js`), so screen looks apply. **Song collections** (`SongCollection`,
  titles by name, `PUT /song_collections/:client_id`) live in the song bank sidebar; **service
  templates** (`ServiceTemplate`, `PUT /service_templates/:client_id`, `POST …/start` makes a new
  study) and the **order of service** (copy for WhatsApp / share / print, built on the device).
  Collections and templates are cached on the device and saved through the outbox
  (`queueRecordSave`), so they work offline. Pure logic is node-tested (`test/javascript/slides_test.mjs`).
- **Paste your own verses** (Nov 2026) — NKJV / NIV / AMP… aren't on BiblioRata (licensed), so a
  pastor pastes the passage from their own Bible app: `paste_verses` dialog (`studies/_slide_tools`,
  opened from the console's Scriptures tab "Paste your own", the queue tools "Paste verses", and the
  Go box "Paste your own verses" → Add & show). `lib/slides/paste_verses.js` (node-tested) strips app
  junk (copyright footers, bible.com links, BG footnote marks — AMP's own [brackets] stay) and finds
  verse numbers (16 / 16. / [16] / ¹⁶ / per line / "John 3:16 …"), else splits by sentences (n 0 =
  no number). Stored as a `scripture_set` whose ref has `own: true` + the version label (≤12 chars)
  and `data.per_slide` (0 fit, 1–3 verses): ≤200 verses / 40 KB (`SlideData::MAX_OWN_VERSES`,
  `OWN_TEXT_BYTES`). Projects/streams/works offline like any scripture set; never touches
  Translation/Verse or search. **Service templates deliberately skip them** (per-sermon; quotation
  allowances are per use).
- **Root word projection** (Nov 2026) — "the Greek word here is agapē…" on the big screen. Preach
  mode: `W` / bar's ℵ Root word (live verse), `Shift+W` / ℵ in the Preview row (previewed verse) open
  the `root_words` card (self-contained popover, `studies/_root_words`): the verse's Strong's-tagged
  KJV words (other translations map through the KJV verse), lemma in Hebrew/Greek, transliteration,
  say-it guide, Strong's no., short meaning (`GLOSSES` + derived from Open Scriptures text —
  `lib/root_words.js`, node-tested), count. Project = a word-study **slide** (`slide.word`, body =
  the study as JSON) through `presentation#_presentSlide`, so projector/stage/phones get it
  (`live_sessions.slide_word`); queue items are `setlist_items.kind = word` (enum 7, word study JSON in `body`). Ask Rabbi:
  `POST /root_words/explain` (`RootWordExplainer`, cached, editable, labelled AI). Data:
  `GET /root_words/:osis/:ch/:v`; offline = `RootWordPack` (`/root_words/pack`, ~2.3 MB gz, KJV
  tokens + lexicon) in IndexedDB (`lib/offline/word_pack.js`, books store code `~strongs`),
  saved on entering preach. Fonts: bundled OFL subsets in `app/assets/fonts/root_words/`.
- **Hold a word, see the original** (Nov 2026) — in the reader, a one-word selection (long-press on
  touch, double-click with a mouse) raises a card under the word: Hebrew/Greek lemma, transliteration,
  say-it, short meaning, KJV count, "Word study →" (`lexicon:open`). `word_reveal` controller on
  `.ps-root` (rides the native selection, so the highlighter bar is untouched; the card goes below the
  word, clear of the touch bar), pure logic in `lib/word_reveal.js` (node-tested), data via
  `verseRootWords` (device word pack, then `/root_words/:osis/:ch/:v`), any translation through the
  KJV tokens. Aa → "Original words" (localStorage `ps:word-reveal`). Styles `ui/word_reveal.css`.
- **Operator console** (Nov 2026) — preach mode's default layout ≥1100×560: toolbar on top (the
  same `.ps-preach-bar`, grouped: state pill LIVE/BLACK/CLEARED/LOGO · Prev/Next · Go live · Back ·
  screen · other screens · help), Service (the queue) left, Preview and Live as true 16:9
  miniatures with their slide lists, a tabbed library below (Scriptures · Songs · Presentations ·
  Pictures · Word study · Looks; a `[data-cx-mount]` panel shows its tab only once something renders
  into it). `studies/_console` draws the regions; **the working pieces keep their markup
  where it was** — `console` controller (on `.ps-root`) measures each `[data-cx-slot]` into
  `--cx-<slot>-x/y/w/h` and `console.css` lays the presented pane, the queue, Preview, the verse
  list, the song bank, the screen panel over them, so Focus view (the full-screen slide, `F` or
  the ⤢ button, remembered per account on the device: `ps-preach-view:<owner>`) is the old DOM
  untouched. Small controllers: `console-live` (state pill, veil, live list → `preach:command`
  `verse`/`slide`), `console-preview` (the Preview miniature; rich slides via `lib/slides`),
  `console-library` (reference box: Enter Preview, Shift+Enter live; translation; Songs click →
  Preview; slide-tool lists), `console-tour` (first run, `ps-console-tour:<owner>`). The add/edit
  form floats in a card (`cx-adding`). Looks: Live is the presented pane under the root's
  `data-look`, its `--safe-x/-y`, `--look-ref-size`, `--ps-bottom-chrome` set from the miniature
  (`console.css`, imported after `slide_themes.css`); the Preview miniature paints with the
  `--look-*` tokens; screen_live's Black / Clear / Logo / Timer / Alert sit in the toolbar and the
  state pill reads `data-screen-mode`. System tests written for the full-screen layout call
  `prefer_focus_view` before entering preach.
- **Next / Prev across chapters and books** (`lib/chapter_step.js`, `presentation#_step`): Malachi 4:6 ⇄
  Matthew 1:1, Exodus 1:1 ← → Genesis 50:26; Genesis 1:1 / Revelation 22:21 stay put with a toast. A
  step pressed while a passage loads (or a single-verse pane opens its chapter) waits
  (`_pendingStep`, 4 s) instead of being dropped; a part-chapter pane ("John 3:17") steps into the rest
  of its chapter (`_planStep`); split regions cross chapters too; a neighbour chapter missing in the
  pane's translation toasts and stays (`back` snapshot). Tests: `test/system/preach_continuation_test.rb`.
- **Book-scoped search** (console library, Nov 2026): "heb heavenly jerusalem" / "hebrews: heavenly
  jerusalem" or the book picker next to the box (Alt+B; "This book" = the book on screen) searches the
  words in that book only — device `rankVerses({books})`, else `/search.json?in=OSIS`. A chip in the
  box shows the book (× / Esc = every book). Without a colon only in Auto/Reference mode and only for
  names/aliases (≥3 letters) or 4+ letters of a name; a guessed book with no hits widens to every book.
  Pure logic `lib/book_scope.js` (node-tested); canon = the picker's `<option data-aliases>`.
- **Combine into one slide + Copy** (Nov 2026): Ctrl/⌘+click / Shift+click queue items → pick bar
  (`setlist#combinePicked` / `copyPicked`); Preview's ✎ Edit / Copy do the same for what is previewed.
  `combine_slide` dialog (`studies/_slide_tools`): auto reference line ("Revelation 13:1, 11"), one verse
  a line, Bold (`**…**`, Ctrl+B) / Highlight (`==…==`, Ctrl+M) → a `scripture_set` with `split: "one"`,
  `combined: true` (✎ reopens it). Slides draw `.set-em` / `.set-hl`; plain text (stage, phones, body,
  Copy) drops the marks. `lib/slides/combine.js` (node-tested), words via `lib/slides/item_words.js`.
- **My Media** (Nov 2026, phase 1) — each account's picture library (`MediaAsset`: the file on
  Active Storage — or a legacy Cloudinary URL — title, default display `{fit, zoom}`, size,
  dimensions, `last_used_at`). `MediaLibrary.add` dedupes by the file's MD5 (= the blob checksum,
  worked out *before* any upload), so the same picture is stored once per account. Every picture a
  signed-in user adds to a service goes through it; picture `SetlistItem`s point at the entry
  (`media_asset_id`) but keep their own URL, their own attachment to the same blob and their own
  `data` (per-service Fit/Fill/Stretch + zoom), so deleting from the library never empties a service
  (the blob can't be purged while attached; Cloudinary copies via `PictureUpload.purge_unused`).
  Console: Pictures → **This service | My Media** (`console_media` controller, `GET/POST /media`
  JSON, list cached on the device in meta `myMedia:<owner>`): search, click = Preview,
  double-click / Go live, "+ Add to service" (queued by library id through the outbox, so it works
  offline), upload (optionally into the service too). Backfill: `MediaBackfill` (migration +
  `bin/rails media:backfill`, idempotent, batched, reuses blobs — no re-upload).
  **Phase 2:** the `/media` page (`media_assets#index` HTML + Turbo Streams, `media_library`
  controller: one-at-a-time uploads with progress, rename / default display saved on change via
  `auto-submit`, search, delete — services that use it keep it, the confirm says so — storage used;
  menu + /more link). Thumbnails: Cloudinary resizes by URL; Active Storage variants only when
  libvips loads (`MediaAsset.thumbnails?` — production has none, so grids lazy-load the picture
  itself). Service templates keep pictures as `{kind: "picture", media_asset_id}` (own entries
  only; `as_device_json` adds the file URL, deleted ones drop out; `start!` queues them).
  **Offline**: `lib/offline/media.js` — Cache Storage `ps-media` keyed by the picture URL (kept
  across deploys, cleared on sign-out); the service worker answers `/rails/active_storage/…` and
  Cloudinary picture requests from it first. Filled by the console's "Save for offline" (this
  service / all of My Media), entering preach (signed in, not Data Saver), "Get ready for Sunday"
  (pictures step) and the /media page's "Save all on this device".
- **Stage display** — `?stage=1` window (`⌗ Stage` button): NOW small / NEXT big / clock, painted
  by `_paintStage()` from the same BroadcastChannel state; hello role `"stage"` so it never flips
  the operator into console mode.
- **Projection screen prefs** — text scale (`--ps-out-scale`) + Regular/Bold, persisted in
  localStorage, broadcast as `{type:"screen"}` and re-sent on output hello (presentation controller).
- **Looks + live controls** (Nov 2026, phase 2A) — `✦ Looks` panel (`.ps-screen-panel`,
  `screen_look` controller): 13 slide templates in `lib/slide_themes.js` (registry + per-study /
  device-default prefs in localStorage `ps-look:*`) drawn by `slide_themes.css` as `--look-*`
  tokens on `[data-look]` — CSS gradients + inline SVG only (offline; node test checks contrast).
  Root gets `data-look`, `data-look-ref` (top/bottom), `data-look-bg`, `data-slide-transition`.
  Custom background picture / looping muted video and the church logo live in IndexedDB
  (`lib/screen_media.js`, db `ps-screen-media`), church name in `ps-screen-brand`. Vellum/Ink/Paper
  are looks (the old `out-theme-*` classes are kept in step). Projector crossfades via View
  Transitions (`lib/slide_transition.js`; Cut setting, reduced motion → cut); words grow/shrink to
  fit (`lib/fit_text.js`). Live toolbar (`.ps-live-toolbar`, `screen_live` controller, in the bar):
  Black (`.`, presentation `_blank`) · Clear `C` (until the next slide) · Logo `O` · Timer `T`
  (countdown → logo at 00:00) · Alert `A` (lower third, also on stage); BroadcastChannel
  `{type:"live"|"look"|"media"|"brand"}`, `[data-screen-state]` badge on the operator, phone remote
  mirrors Black/Clear/Logo (`here` carries the state). Both controllers are self-contained
  components meant to be remounted in the coming console redesign. Scripture sets / seminars
  (phase 2B rich slides) take the look via `--ps-slide-ref-color` + `.set-ref`/`.sem-*` rules
  and fit as prose; pictures and PDF pages fill the 16:9 frame untouched.
- **Phone remote** — `☎ Remote` mints a secret 6-char pairing code + QR (`RemotesController#create`,
  nothing persisted); phone opens `/remote/:code` (`remote_pad` Stimulus controller) and both ends
  join `RemoteChannel` (pure relay with presence ping). Pad commands (next/prev/chase) reach the
  presentation controller as `preach:command` window events. The code is never shown on the
  projector — only the holder of the QR can drive the screen.
- **Home: Today + the illuminated Bible** (Nov 2026) — Home (`studies/index`, `studies/home/*`,
  `ui/home.css`, ornaments in `ui/illuminated.css`) leads with the **Today hero** (FaithArt painting,
  DailyWord verse with an illuminated initial — `illuminated()` / `illuminated_heading()` in
  `HomeHelper`, "Begin today · ~5 min"), then a Continue rail (scroll-snap), Words of the faith,
  For you (`ForYou` — real data only), From fellow readers (`studies/home/_voices`: publishable
  testimonials, `shatter-slider`; hidden when none), quick actions, studies (only those NOT in the
  rail — `home_rail_studies`). Glossary art: `config/faith_art.yml` maps every seeded slug so
  neighbouring slides never share a picture (`faith_art_test`). `Daypart` (Lagos clock; `?at=HH:MM`
  outside production) sets `data-daypart` = dawn/day/evening, a tint layer over the theme.
  **Today flow** `/today/begin` (`TodayFlowsController`, `TodayFlow`, `today_flow` controller,
  `ui/today.css`): verse (Listen = `reader` controller's device voice) → passage → reflection →
  word of the faith (reviewed only) → prayer → Amen (a drawn SVG seal, `.tf-seal-mark`). `PUT /today/:date/done` → `DailyCompletion`
  (daily streak, idempotent); offline it goes through the outbox (`today-done`), guests keep it in
  localStorage (`lib/today_state.js`, node-tested). Saved offline (service worker OWN/CORE pages).
  **Pastor mode** (`users.pastor_mode`, nil = on if the account has a queue or went live; switch
  in /more): `ThisSunday` card first on Home (phones <640px: compact —
  summary line + 3 buttons; the order of service folds out via `sunday_card#toggle`) — order of service, readiness, Open service
  (`?queue=1`), Present (`?present=1`), Get ready (`?ready=1` runs `sunday_ready`).
  **Services that happened** (Nov 2026, `Study::Serving`): the first time on a day a queue item goes
  live in preach mode, `setlist#_setLive` → `lib/offline/served.js` queues one `POST
  /studies/:id/service/served {at}` per study per day (outbox op `service-served`, not counted as a
  pending change; device meta `served:<id>`) → `studies.last_served_at`. Days are the app calendar
  (`Study.service_date`, Lagos — no per-user zone yet; JS `lib/service_day.js`, node-tested). Once
  that day has passed, `ThisSunday` treats the study as past (unless "Keep using it"), and Home
  shows `studies/home/_sunday_plan`: "Last Sunday, 22 Nov · name · N items" + Plan this Sunday —
  Start fresh (`POST /services`), Reuse (`POST /services {from}` → `copy_service!`), a template
  (`planned_for` marks a new service as this Sunday's even while empty). The queue shows
  `studies/_service_reset` (`service_reset` controller, decided on the device): Start fresh →
  `setlist:start-fresh` → outbox op `setlist-clear` (`POST …/service/start_fresh {key}` moves the
  items into an archived copy "Service · 22 Nov 2026": `archived_at`/`archived_from_id`/
  `archive_key`, never This Sunday, hidden from study lists via `Study.shelf`) with an Undo toast
  (`setlist-restore` → `…/service/undo`); Keep using it → `…/service/keep` (`service_kept_at`).
  `/services` lists past services (menu, More, Home card) to reopen or reuse — today's too (tagged
  Today), and a service projected offline shows from the device's outbox ("waiting to sync",
  `past_services` controller; the served op carries the study name) until its ping syncs. `syncNow`
  flushes background-only ops (served pings, pane visits) on load / `online` as well.
- **Audio Bible player** (Nov 2026) — `reader` controller (per pane) has three engines: `audio`
  (server narration — human KJV / AI voices — in one shared `<audio>`), `speech` (browser
  speechSynthesis) and `native` (Android app's `BiblioRataNative`); the phone voices speak one verse
  per utterance so pause / prev / next / repeat work by verse (resume restarts the verse; the Android
  voice has one speed). A verse map (server `timings`, else estimated by verse length) drives
  prev/next, repeat-verse and "Play from here" (verse action bar → `listen:play {pane, verse}`).
  `studies/_listen_player` + `listen_player` controller = the bar (in-flow above the phone tab bar,
  `html.ui-has-player` lifts floating bars by `--lp-h`), talking through `listen:command` /
  `listen:state`; repeat + sleep timer state in `lib/listen_controls.js` (node-tested), speed in
  the Listen sheet's localStorage (`storeListenOptions`). Audio that fails to load, offline or a
  known-slow network → the phone voice. Tests: `test/system/listen_player_test.rb`.
- **Admin ("Overseer")** — `/admin`, `users.admin` flag (`bin/rails admin:grant EMAIL=...`),
  read-only overview: totals, live-now sessions, recent accounts/studies/live services.

## Access model — open app, gated saves (by user request)

The workspace is **open to guests**; only *saving* requires an account.
- **Guests** get a session-scoped study (`Study.user_id` is nullable; the id lives in
  `session[:guest_study_id]`). They can create studies, look up verses, switch translations,
  use cross-references, AI find, and the book browser — all without logging in.
- **Gated (require an account)**: notes auto-save (`panes#update` with `autosave` → 401 for
  guests), highlights (`highlights#*` → 401 for guests). The front-end listens for a 401 and
  dispatches a `auth:required` window event; `auth_gate` Stimulus controller opens a
  "create an account to save" modal.
- **Registration**: `RegistrationsController` (`resource :registration`) + a styled sign-up page.
  On sign-in *or* sign-up, `claim_guest_study` adopts the guest's session study into the new
  account and redirects there, so guests never lose work.
- `current_study(id)` in `ApplicationController` resolves owner-or-guest and 404s otherwise.
  Controllers use `allow_unauthenticated_access` for read paths; writes check `authenticated?`.

## Out of scope (don't build)

Real-time collaboration · native apps (the web reader is responsive down to phones) ·
audio/video · social/sharing · copyrighted translations.
