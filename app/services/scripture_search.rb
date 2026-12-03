# Full-text Bible search the way a KJV Bible app does it ("dew rain" lists the
# verses holding both words, words marked). One translation, optionally one
# testament or one book. Results come in tiers, then in Bible order:
#
#   1. phrase  — the words side by side, as typed ("the dew of heaven")
#   2. all     — every word somewhere in the verse
#   3. partial — some of the words (more of them first)
#
# Words are matched by their English stem (Postgres' text_vector), so "rain"
# also finds "rained". Stop words ("the", "of") don't count. Bible order inside
# a tier keeps the list the same on every run — except that a verse holding
# every word exactly as typed, small ones too ("I and my Father one" → John
# 10:30, whose "I", "and", "my" are stop words), comes first in its tier.
#
#   result = ScriptureSearch.call("dew rain", translation: kjv, scope: "ot")
#   result.hits.first.verse  # => Deuteronomy 32:2
#   result.hits.first.tier   # => :all
#   result.all_count         # => verses containing every word
#   ScriptureSearch.highlight(text, result.query_tsquery) — see #highlighted
#
# The device has the same ranking for downloaded Bibles: lib/scripture_search.js.
class ScriptureSearch
  LIMIT = 250
  # One stem matched (0 or 1) and the typed words as a phrase, values bound.
  HIT_TEMPLATE = "(verses.text_vector @@ CAST(? AS tsquery))::int".freeze
  PHRASE_TEMPLATE = "(verses.text_vector @@ phraseto_tsquery('english', ?))".freeze
  MARK_OPEN = "⟦".freeze  # ⟦ — never in Scripture text; swapped for <mark>
  MARK_CLOSE = "⟧".freeze # ⟧
  SCOPES = %w[ all ot nt ].freeze

  Hit = Struct.new(:verse, :tier, :matched, :marked, keyword_init: true) do
    # The verse text, HTML-escaped, with the matched words in <mark>.
    def highlighted
      ERB::Util.html_escape(marked.presence || verse.text)
               .gsub(MARK_OPEN, "<mark>").gsub(MARK_CLOSE, "</mark>").html_safe
    end

    def reference = "#{verse.book.name} #{verse.chapter}:#{verse.verse_number}"
  end

  Result = Struct.new(:query, :words, :terms, :hits, :all_count, :any_count, :phrase_count, :scope, keyword_init: true) do
    def blank? = words.empty?
    def any? = hits.any?
    def empty? = hits.empty?
    def truncated? = any_count > hits.size
    def all_hits = hits.select { |h| h.tier != :partial }
    def partial_hits = hits.select { |h| h.tier == :partial }

    # "dew and rain" — the words as typed (stop words left out).
    def terms_label = terms.to_sentence(two_words_connector: " and ", last_word_connector: " and ")
  end

  def self.call(...) = new(...).call

  def initialize(query, translation:, scope: nil, limit: LIMIT)
    @query = query.to_s.squish.first(200)
    @translation = translation
    @scope = scope.to_s.presence || "all"
    @limit = limit
  end

  def call
    words = lexemes
    return empty_result(words) if words.empty? || @translation.nil?

    # Every value reaches Postgres through sanitize_sql_array or a where(?) bind:
    # the stems as tsquery text, the typed phrase, the whole-word patterns.
    any_q = tsquery_text(words) # "'love' | 'neighbour'"
    rel = scoped(Verse.where(translation: @translation).joins(:book))
    rel = rel.where("verses.text_vector @@ CAST(? AS tsquery)", any_q)

    hits_sql = words.map { |w| ActiveRecord::Base.sanitize_sql_array([ HIT_TEMPLATE, tsquery_text([ w ]) ]) }.join(" + ")
    phrase_sql = words.size > 1 ? ActiveRecord::Base.sanitize_sql_array([ PHRASE_TEMPLATE, @query ]) : "false"
    exact = exact_sql(words)
    headline = ActiveRecord::Base.sanitize_sql_array([ "ts_headline('english', verses.text, CAST(? AS tsquery), ?)", any_q,
                                                       "HighlightAll=true, StartSel=#{MARK_OPEN}, StopSel=#{MARK_CLOSE}" ])

    counts = rel.pick(Arel.sql(ActiveRecord::Base.sanitize_sql_array([
      "count(*), count(*) FILTER (WHERE (#{([ HIT_TEMPLATE ] * words.size).join(" + ")}) = ?), count(*) FILTER (WHERE #{words.size > 1 ? PHRASE_TEMPLATE : 'false'})",
      *words.map { |w| tsquery_text([ w ]) }, words.size, *(words.size > 1 ? [ @query ] : [])
    ])))

    rows = rel.includes(:book)
              .select("verses.*",
                      "#{phrase_sql} AS phrase_hit",
                      "#{hits_sql} AS words_hit",
                      "#{exact} AS exact_hit",
                      "#{headline} AS marked_text")
              .reorder(Arel.sql("phrase_hit DESC, words_hit DESC, exact_hit DESC, books.position, verses.chapter, verses.verse_number"))
              .limit(@limit)
              .to_a

    hits = rows.map do |v|
      tier = if v.phrase_hit then :phrase
      elsif v.words_hit.to_i >= words.size then :all
      else :partial
      end
      Hit.new(verse: v, tier:, matched: v.words_hit.to_i, marked: v.marked_text)
    end

    Result.new(query: @query, words:, terms: typed_terms, hits:, any_count: counts[0].to_i, all_count: counts[1].to_i,
               phrase_count: counts[2].to_i, scope: @scope)
  end

  private

  def empty_result(words)
    Result.new(query: @query, words:, terms: typed_terms, hits: [], all_count: 0, any_count: 0, phrase_count: 0, scope: @scope)
  end

  # The query's stems as Postgres sees them, in typed order, stop words out.
  def lexemes
    return [] if @query.blank?
    sql = ActiveRecord::Base.sanitize_sql_array([
      "SELECT lexeme FROM unnest(to_tsvector('english', ?)) ORDER BY positions[1]", @query
    ])
    ActiveRecord::Base.connection.select_values(sql).uniq.first(12)
  end

  # The typed words that count (not stop words), lower-case, once each.
  def typed_terms
    words = @query.downcase.scan(/[\p{L}'’]+/).uniq.first(12)
    return [] if words.empty?
    sql = ActiveRecord::Base.sanitize_sql_array([
      "SELECT w FROM unnest(ARRAY[?]::text[]) WITH ORDINALITY AS t(w, i) " \
      "WHERE length(to_tsvector('english', w)::text) > 0 ORDER BY i", words
    ])
    ActiveRecord::Base.connection.select_values(sql)
  end

  # Every typed word, whole, in the verse (case- and apostrophe-blind) — only
  # worth asking when stop words were typed that the stems leave out.
  def exact_sql(words)
    typed = @query.downcase.delete("'’").scan(/[a-z]+/).uniq.first(12)
    return "false" unless typed.size > words.size

    "(" + typed.map { |w| ActiveRecord::Base.sanitize_sql_array([ "regexp_replace(lower(verses.text), '[''’]', '', 'g') ~ ?", "\\m#{w}\\M" ]) }.join(" AND ") + ")"
  end

  def scoped(rel)
    case @scope
    when "ot" then rel.where(books: { testament: Book.testaments[:old] })
    when "nt" then rel.where(books: { testament: Book.testaments[:new] })
    when "all" then rel
    else
      book = Book.find_by_osis(@scope)
      book ? rel.where(book_id: book.id) : rel
    end
  end

  # tsquery text matching any of the stems, each taken literally (they are
  # already stems): ["love", "o'er"] → "'love' | 'o''er'".
  def tsquery_text(words) = words.map { |w| "'#{w.gsub("'", "''")}'" }.join(" | ")
end
