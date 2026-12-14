class StudiesController < ApplicationController
  # The workspace is open to everyone; only saving (notes/highlights/account) needs auth.
  allow_unauthenticated_access only: %i[ index show create update destroy cross_references suggest quick_find search commentary lexicon rabbi rabbi_diagram rabbi_illustration ai_request sermon share_card prayer ]

  before_action :set_study, only: %i[ show update destroy suggest quick_find ai_request search cross_references commentary lexicon rabbi rabbi_diagram rabbi_illustration sermon share share_card prayer ]

  # Every action below calls a paid AI provider. They need a (free) account, a
  # per-user burst limit, and a per-user daily allowance (AiBudget); AiChat and
  # OpenaiImage add a global daily backstop on top. Guests get a 401 that the
  # Turbo Frame (or JSON caller) renders as a "create an account" prompt.
  AI_ACTIONS = %i[ suggest quick_find rabbi rabbi_diagram rabbi_illustration prayer ].freeze
  AI_FRAMES = {
    suggest: "ai_results", rabbi: "rabbi_drawer",
    rabbi_diagram: "rabbi_diagram_frame", rabbi_illustration: "rabbi_illustration_frame"
  }.freeze
  AI_QUERY_LIMIT = 500 # chars of user-typed text we'll forward to a model

  before_action :require_account_for_ai, only: AI_ACTIONS
  rate_limit to: 20, within: 1.minute, only: AI_ACTIONS, name: "ai-burst",
             by: -> { Current.user&.id || request.remote_ip }, with: -> { ai_refused(:rate, :too_many_requests) }
  before_action :charge_daily_ai_allowance, only: AI_ACTIONS

  # Guests can create studies without an account — keep that from being a
  # free way to fill the database.
  rate_limit to: 30, within: 10.minutes, only: :create, name: "study-create",
             with: -> { redirect_to root_path, alert: "You're creating studies very quickly — please wait a moment." }

  def index
    @daily_word = DailyWord.today
    if authenticated?
      @studies = current_user.studies.shelf.recent.includes(panes: :translation).limit(HOME_STUDIES).to_a
      @resume = @studies.find { |s| !s.quick_present? }
      @active_plan = current_user.reading_plans.recent.first
      @plan_progress = @active_plan&.progress
      @show_guide = current_user.guide_dismissed_at.blank?
      @today_status = DailyCompletion.status_for(current_user)
      @sunday = ThisSunday.for(current_user) if current_user.pastor_mode?
      @service_templates = current_user.service_templates.recent_first.limit(8).to_a if @sunday&.past?
      set_faith_term_of_the_day
      @for_you = ForYou.call(studies: @studies, terms: @faith_visible_terms, active_plan: @active_plan, skip_term: @faith_term)
    elsif hotwire_native_app?
      # Inside the apps Home is a tab, not a sales pitch: the same Bible-first
      # home without the personal parts, and a gentle invitation to sign up.
      @studies = []
      @guest = true
      @resume = guest_home_study
      set_faith_term_of_the_day
    else
      # Website visitors get the landing page, with the glossary slider too
      # (reviewed words only).
      @canon_stats = canon_stats
      @testimonials = Testimonials::Testimonial.publishable.featured_first.limit(6)
      set_faith_term_of_the_day
      return render :landing
    end
    @canon_stats = canon_stats
    @testimonials = Testimonials::Testimonial.publishable.featured_first.limit(6).to_a
    @verse_art = FaithArt.for_passage(@daily_word&.osis_code || "Ps", DailyWord.today_date)
    @daypart = home_daypart
  end

  def show
    # The service worker saving pages for offline use (X-Offline-Precache) is
    # not the reader opening the study: don't reshuffle "recent" or prompt.
    precache = request.headers["X-Offline-Precache"].present?
    @study.touch_opened! unless precache
    @studies = authenticated? ? current_user.studies.shelf.recent : []
    # ?verse=2-4 (search results, key verses): mark those verses in pane I.
    # With no verse in the URL, fall back to the verse the reader last left the
    # first pane on, so re-opening the Bible restores the exact spot, not just
    # the chapter.
    @focus_verses = ChapterFocus.clean(params[:verse]).presence || @study.panes.first&.focus_verse
    # A returning reader with a shelf of studies is a happy one — offer the
    # testimonial widget (the gem throttles: max 2 auto-prompts, 180 days apart).
    testimonial_prompt! if authenticated? && @studies.size >= 2 && !precache
  end

  def create
    study =
      if authenticated?
        current_user.studies.create!(name: study_name, pane_count: pane_count_param)
      else
        Study.create!(user: nil, name: study_name, pane_count: pane_count_param).tap do |s|
          session[:guest_study_id] = s.id
        end
      end
    # Quick-open from the welcome page: drop the typed reference straight into
    # pane I. Even an unparseable string goes in — the pane renders its own
    # gentle "not found" state, which beats bouncing the visitor back.
    if params[:reference].present?
      study.panes.first&.update(reference: params[:reference].to_s.strip)
      # Compare from the home page: the other panes show the same passage in
      # other translations straight away.
      study.seed_compare_panes! if study.pane_count > 1
    end
    redirect_to study
  end

  def update
    @study.update(study_params)
    if @study.saved_change_to_pane_count?
      before, after = @study.saved_change_to_pane_count
      @study.sync_panes!
      @study.seed_compare_panes! if after > before
    end
    redirect_to @study
  end

  def destroy
    @study.destroy
    redirect_to root_path, status: :see_other
  end

  def suggest
    @query = ai_query
    @result = ScriptureSuggester.call(@query)
    render partial: "studies/ai_results", locals: { study: @study, query: @query, result: @result }
  end

  # Preach-mode quick search (JSON): the projection volunteer types anything
  # the preacher mentioned — "the walls of jericho", "azusa street", "the
  # crusaders" — and gets a short projectable explanation card plus validated
  # Scripture references. Verse text still comes only from our own DB.
  def quick_find
    query = ai_query
    return render json: { ok: false, error: "blank" } if query.empty?

    # The model can take 20 s+: the work runs in AiRequestJob and the Go box
    # polls poll_url (studies#ai_request), so this returns in milliseconds.
    req = AiRequest.start!(user: current_user, study: @study, kind: "quick_find", params: { q: query })
    render json: { ok: false, pending: true, status: "pending", poll_url: ai_request_study_path(@study, token: req.token) },
           status: :accepted
  end

  # Polled by the page while an AI request thinks: 202 until the worker has
  # answered, then the answer in the shape the caller always rendered (JSON
  # for Quick Find, the Turbo Frame for the Rabbi / an illustration). Only the
  # signed-in user who asked, on a study they can open, can read it.
  def ai_request
    return head(:unauthorized) unless authenticated?

    req = AiRequest.find_by(token: params[:token].to_s, user_id: current_user.id, study_id: @study.id)
    return head(:not_found) unless req

    req.fail!(:timeout) if req.stale?
    if req.pending?
      return render json: { status: "pending", elapsed: (Time.current - req.created_at).round }, status: :accepted
    end

    render_ai_request(req)
  end

  def search
    @query = params[:q].to_s
    @translation = Translation.find_by(id: params[:translation_id]) ||
                   Translation.find_by(code: "KJV") || Translation.first
    result = ScriptureSearch.call(@query, translation: @translation, scope: params[:scope])
    render partial: "studies/search_results",
           locals: { study: @study, query: @query, result:, translation: @translation }
  end

  def commentary
    book = Book.find_by_osis(params[:osis])
    return head(:not_found) unless book

    @book = book
    @chapter = params[:chapter].to_i
    @entries = Commentary.for_chapter(book, @chapter)
    render partial: "studies/commentary_results",
           locals: { book:, chapter: @chapter, entries: @entries }
  end

  def lexicon
    @strongs = params[:strongs].to_s.upcase
    @entry = LexiconEntry.lookup(@strongs)
    occurrences = Verse.with_strongs(@strongs)
    @count = occurrences.count
    @samples = occurrences.includes(:book).joins(:book)
                          .order("books.position", "verses.chapter", "verses.verse_number").limit(8)
    render partial: "studies/lexicon_results",
           locals: { study: @study, strongs: @strongs, entry: @entry, count: @count, samples: @samples }
  end

  def share
    return head(:forbidden) unless authenticated? && @study.user_id == current_user.id
    token = @study.ensure_share_token!
    respond_to do |format|
      format.json { render json: { url: shared_study_url(token), token: token } }
    end
  end

  def sermon
    @manuscript = SermonManuscript.new(@study, current_user: authenticated? ? current_user : nil)
    respond_to do |format|
      format.html
      format.md do
        filename = @study.name.to_s.parameterize.presence || "study"
        send_data @manuscript.to_markdown,
                  filename: "#{filename}.md",
                  type: "text/markdown",
                  disposition: "attachment"
      end
    end
  end

  # The "AI Rabbi": explain a highlighted span of Scripture with full-chapter
  # context + cross-references, under strict interpretive guardrails.
  def rabbi
    verses = rabbi_verses
    verse = verses.first
    @selection = ai_query
    exposition = RabbiExposition.new(verse:, verses:, selection: @selection, study: @study)

    # An answer already cached (same verses + words), or one that can't reach
    # the model at all (no verse / blank), renders at once. Anything that needs
    # the model thinks in the background and the drawer polls for it.
    if verse.nil? || @selection.empty? || exposition.cached?
      @result = exposition.call
      return render partial: "studies/rabbi_results",
                    locals: { study: @study, result: @result,
                              verse_id: verse&.id, verse_ids: verses.map(&:id).join(",") }
    end

    req = AiRequest.start!(user: current_user, study: @study, kind: "rabbi",
                           params: { q: @selection, verse_ids: verses.map(&:id) })
    render_ai_pending(req, frame_id: "rabbi_drawer")
  end

  # On-demand "Draw this": render just the diagram frame for the Rabbi drawer.
  def rabbi_diagram
    verse = Verse.includes(:book, :translation).find_by(id: params[:verse_id])
    diagram = RabbiDiagram.call(verse:, selection: ai_query, study: @study)
    render partial: "studies/rabbi_diagram", locals: {
      study: @study, verse_id: params[:verse_id], selection: ai_query,
      svg: (diagram.ok? ? diagram.svg : nil), state: (diagram.ok? ? :ready : diagram.error)
    }
  end

  # On-demand "Illustrate this passage": render just the illustration frame with
  # a real, painted picture of the scene (illuminated-manuscript style). Capped at
  # a few generations per user per day so it can't run up an OpenAI bill. The
  # slot is reserved atomically BEFORE the paid call and handed back on failure,
  # so parallel clicks can't overshoot the cap.
  def rabbi_illustration
    verses = rabbi_verses
    quota = IllustrationQuota.for(IllustrationQuota.key_for(current_user))

    unless quota.reserve!
      return render_rabbi_illustration(verses, state: :quota, remaining: 0)
    end
    if verses.empty?
      quota.release!
      return render_rabbi_illustration(verses, remaining: quota.remaining)
    end

    # Painting takes ~35 s: the slot is held by the request and handed back by
    # the job if no picture comes of it.
    style = RabbiIllustration::STYLES.key?(params[:style].to_s) ? params[:style].to_s : RabbiIllustration::DEFAULT_STYLE
    req = AiRequest.start!(user: current_user, study: @study, kind: "rabbi_illustration", quota:,
                           params: { q: ai_query, verse_ids: verses.map(&:id), style: })
    render_ai_pending(req, frame_id: "rabbi_illustration_frame",
      retry_url: rabbi_illustration_study_path(@study, verse_id: verses.first.id, verse_ids: verses.map(&:id).join(","),
                                               q: ai_query, style:))
  end

  # Metadata for the share modal: the canonical reference, the text to render on
  # the card, and the public share URL. Resolves from either a single verse
  # (verse_id, from the highlight popover) or a passage (osis + chapter [+ range]).
  def share_card
    data = build_share_card
    return head(:not_found) unless data
    render json: data
  end

  # The shareable chapter prayer (AI-composed, cached). Open to everyone; degrades
  # gracefully to ok:false when no provider key is configured.
  def prayer
    book = Book.find_by_osis(params[:osis])
    return head(:not_found) unless book

    chapter = params[:chapter].to_i
    translation = Translation.find_by(code: params[:translation].presence)
    result = ChapterPrayer.call(book:, chapter:, translation:)
    render json: {
      ok: result.ok?, reference: result.reference, prayer: PlainText.call(result.prayer), error: result.error,
      url: passage_url(PassageSlug.slug_for(osis: book.osis_code, chapter:), prayer: 1)
    }
  end

  def cross_references
    book = Book.find_by_osis(params[:osis])
    return head(:not_found) unless book

    translation = Translation.find_by(code: params[:translation].presence) || Translation.find_by(code: "KJV")
    @origin = "#{book.name} #{params[:chapter]}:#{params[:verse]}"
    @rows = CrossReferenceLookup.for_verse(
      book:, chapter: params[:chapter].to_i, verse: params[:verse].to_i, translation:
    )
    @backlinks = authenticated? ? BacklinksLookup.for(
      user: current_user, book: book,
      chapter: params[:chapter].to_i, verse: params[:verse].to_i
    ) : []
    render partial: "studies/xref_results",
           locals: { study: @study, origin: @origin, rows: @rows, backlinks: @backlinks }
  end

  private

  HOME_STUDIES = 30 # the ☰ menu's list too

  def canon_stats
    # Only what readers can actually open: a translation held back for its
    # licence (Translation.available leaves it out) is not counted or claimed.
    Rails.cache.fetch("home_canon_stats_v2", expires_in: 12.hours) do
      offered = Translation.available
      { translations: offered.count, verses: Verse.where(translation_id: offered.select(:id)).count,
        cross_references: CrossReference.count }
    end
  end

  # Home's time-of-day tint (Daypart). Outside production ?at=HH:MM stands in
  # for the clock, for screenshots and design review.
  def home_daypart
    now = Time.current
    if !Rails.env.production? && params[:at].to_s.match?(/\A\d{1,2}:\d{2}\z/)
      h, m = params[:at].split(":").map(&:to_i)
      now = now.in_time_zone(DailyWord::TIME_ZONE).change(hour: h % 24, min: m % 60)
      @daypart_fixed = true
    end
    Daypart.at(now)
  end

  # An app guest's Bible-tab study (ReadController keeps it in the session).
  def guest_home_study
    Study.includes(panes: :translation).find_by(id: session[:guest_study_id], user_id: nil) if session[:guest_study_id]
  end

  # Home's glossary slider starts at the Glossary of the Faith's word of the
  # day: the same term for everyone on a date (reviewers' rotation includes
  # drafts). No slider when no term is visible.
  def set_faith_term_of_the_day
    @faith_date = DailyWord.today_date
    @faith_term = FaithTerm.of_the_day(@faith_date, scope: FaithTerm.visible_to(current_user))
    return unless @faith_term

    set_faith_slides
  end

  # A slider of glossary words on the home page, starting with
  # today's word and carrying on in the same order the daily word walks.
  FAITH_SLIDES = 12

  def set_faith_slides
    terms = @faith_visible_terms = FaithTerm.visible_to(current_user).in_order.to_a
    start = terms.index(@faith_term) || 0
    @faith_slides = terms.rotate(start).first(FAITH_SLIDES)
    strongs = @faith_slides.filter_map { |t| t.root_strongs.first }
    lexicon = LexiconEntry.where(strongs:).index_by(&:strongs)
    @faith_slide_roots = @faith_slides.to_h { |t| [ t.id, lexicon[t.root_strongs.first] ] }
    @faith_total = terms.size
  end

  # The highlight popover sends every verse the selection touched (verse_ids),
  # falling back to a single verse_id. Load them all, ordered, same chapter.
  def rabbi_verses
    ids = Array(params[:verse_ids].presence || params[:verse_id]).flat_map { |v| v.to_s.split(",") }
              .map { |s| s.strip.to_i }.reject(&:zero?).uniq
    return [] if ids.empty?
    Verse.includes(:book, :translation).where(id: ids)
         .sort_by { |v| [ v.chapter, v.verse_number ] }
  end

  def ai_query = params[:q].to_s.strip[0, AI_QUERY_LIMIT]

  def require_account_for_ai
    ai_refused(:auth, :unauthorized) unless authenticated?
  end

  def charge_daily_ai_allowance
    ai_refused(:daily, :too_many_requests) unless AiBudget.charge_user(current_user.id)
  end

  # Refuse an AI request in the shape its caller understands: the matching Turbo
  # Frame for the drawer/search UIs (Turbo renders a frame from a 4xx response),
  # JSON for the fetch()-based quick find and prayer.
  def ai_refused(reason, status)
    frame = AI_FRAMES[action_name.to_sym]
    if frame && !request.format.json?
      render partial: "studies/ai_gate", locals: { frame_id: frame, reason: reason }, status: status
    else
      error = { auth: "auth_required", rate: "rate_limited", daily: "daily_limit" }.fetch(reason)
      render json: { ok: false, error: error }, status: status
    end
  end

  def render_rabbi_illustration(verses, image: nil, caption: nil, annotations: nil, state: nil, remaining: nil, style: nil,
                                selection: ai_query)
    render partial: "studies/rabbi_illustration", locals: {
      study: @study, verse_id: verses.first&.id, verse_ids: verses.map(&:id).join(","),
      selection:, image:, caption:, annotations:, state:, remaining:,
      style: (style || params[:style])
    }
  end

  # The "thinking" frame: the rabbi controller polls data-url until the answer
  # is in (see studies#ai_request).
  def render_ai_pending(req, frame_id:, retry_url: nil)
    render partial: "studies/ai_pending", locals: {
      frame_id:, kind: req.kind, url: ai_request_study_path(@study, token: req.token), retry_url:
    }
  end

  def render_ai_request(req)
    params_h = req.params.to_h
    case req.kind
    when "quick_find"
      payload = req.done? ? req.result.to_h : { "ok" => false, "error" => req.error.presence || "api" }
      render json: payload.merge("status" => req.status)
    when "rabbi"
      verses = AiWork.verses_for(params_h["verse_ids"])
      result = if req.done?
        AiWork.rabbi_result(req.result)
      else
        RabbiExposition::Result.new(ok: false, error: (req.error.presence || "api").to_sym, selection: params_h["q"])
      end
      render partial: "studies/rabbi_results",
             locals: { study: @study, result:, verse_id: verses.first&.id, verse_ids: verses.map(&:id).join(",") }
    when "rabbi_illustration"
      verses = AiWork.verses_for(params_h["verse_ids"])
      result = req.done? ? AiWork.illustration_result(req.result) : nil
      ok = result&.ok?
      render_rabbi_illustration(verses,
        image:       (ok ? result.image : nil),
        caption:     (ok ? result.caption : nil),
        annotations: (ok ? result.annotations : nil),
        state:       (ok ? :ready : (result&.error || req.error.presence&.to_sym || :api)),
        style:       params_h["style"],
        selection:   params_h["q"].to_s,
        remaining:   IllustrationQuota.for(IllustrationQuota.key_for(current_user)).remaining)
    end
  end

  def build_share_card
    verse = params[:verse_id].present? &&
            Verse.includes(:book, :translation).find_by(id: params[:verse_id])

    if verse
      book, chapter = verse.book, verse.chapter
      v_start = v_end = verse.verse_number
      translation = verse.translation
      reference = "#{book.name} #{chapter}:#{v_start}"
      text = params[:q].presence || verse.text
    else
      book = Book.find_by_osis(params[:osis])
      return nil unless book

      chapter = params[:chapter].to_i
      v_start = params[:verse_start].presence&.to_i
      v_end   = params[:verse_end].presence&.to_i
      translation = Translation.find_by(code: params[:translation].presence) ||
                    Translation.find_by(code: "KJV")
      verses = Verse.passage(translation:, book:, chapter:, verse_start: v_start, verse_end: v_end)
      return nil if verses.empty?
      reference = passage_reference_label(book, chapter, v_start, v_end)
      text = params[:q].presence || verses.map(&:text).join(" ")
    end

    slug = PassageSlug.slug_for(osis: book.osis_code, chapter:, verse_start: v_start, verse_end: v_end)
    {
      reference:, translation: translation&.name, translation_code: translation&.code,
      osis: book.osis_code, chapter:, text: text.to_s, slug:,
      url: passage_url(slug, t: translation&.code)
    }
  end

  def passage_reference_label(book, chapter, v_start, v_end)
    return "#{book.name} #{chapter}" if v_start.blank?
    label = "#{book.name} #{chapter}:#{v_start}"
    label += "-#{v_end}" if v_end && v_end != v_start
    label
  end

  def set_study
    @study = current_study(params[:id])
  end

  def study_name
    return params[:name] if params[:name].present?
    # Quick-open studies name themselves after the passage ("John 3:16").
    if params[:reference].present?
      parsed = ReferenceParser.call(params[:reference].to_s)
      return parsed.label if parsed.valid?
    end
    "Untitled Study"
  end

  def study_params
    permitted = params.require(:study).permit(:name, :pane_count, :sync_scroll)
    permitted[:pane_count] = permitted[:pane_count].to_i.clamp(1, 4) if permitted[:pane_count].present?
    permitted
  end

  def pane_count_param
    return 1 if params[:pane_count].blank?
    params[:pane_count].to_i.clamp(1, 4)
  end
end
