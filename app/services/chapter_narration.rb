# Narrate one chapter into a cached mp3 on a ChapterAudio record: build the
# spoken text (a short heading, then every verse — no verse numbers, they read
# terribly aloud), chunk it under the TTS input cap at verse boundaries,
# synthesize each chunk with the record's voice (Google or OpenAI), and attach
# the concatenated audio. Sequentially
# encoded mp3 segments concatenate cleanly, so no transcoding is needed.
class ChapterNarration
  MAX_CHUNK = 3800 # comfortably under OpenaiSpeech::MAX_INPUT

  def self.call(chapter_audio) = new(chapter_audio).call

  def initialize(chapter_audio)
    @record = chapter_audio
  end

  def call
    verses = Verse.where(translation: @record.translation, book: @record.book,
                         chapter: @record.chapter).order(:verse_number)
    return fail!(:no_verses) if verses.empty?

    audio = "".b
    chunk_texts(verses).each do |text|
      result = synthesize(text)
      return fail!(result.error || :api) unless result.ok?
      audio << result.audio
    end

    @record.audio.attach(io: StringIO.new(audio), filename: filename, content_type: "audio/mpeg")
    @record.update!(status: :ready, error: nil, generated_at: Time.current)
    true
  end

  private

  # Seam for tests (mirrors FakeRabbi / FakeChapterPrayer).
  def synthesize(text)
    voice = AudioVoices.find(@record.voice) || AudioVoices.default_openai
    case voice.provider
    when :google then GoogleSpeech.synthesize(text, voice: voice.provider_voice, language: voice.language)
    else OpenaiSpeech.synthesize(text, voice: voice.provider_voice)
    end
  end

  # The KJV prints LORD, GOD, JEHOVAH and some inscriptions ("I AM THAT I AM",
  # "HOLINESS TO THE LORD") in capitals; text-to-speech voices can spell those
  # out ("L-O-R-D"), so they're read as ordinary words. Same rules as the phone
  # voice (app/javascript/lib/spoken_text.js): divine names keep a capital, the
  # first word of a run of capitals keeps one and the rest are lower-cased;
  # single letters ("I", "A") and roman numerals ("II") are left alone.
  DIVINE = %w[LORD GOD JEHOVAH JAH].freeze
  ROMAN = /\AM{0,4}(CM|CD|D?C{0,3})(XC|XL|L?X{0,3})(IX|IV|V?I{0,3})\z/
  WORD = /[\p{L}\p{N}_]+(?:['’][\p{L}\p{N}_]+)*/
  CAPS = /\A\p{Lu}+(?:['’]\p{Lu}+)*\z/

  def self.spoken(text)
    previous_caps = false
    text.to_s.strip.gsub(WORD) do |word|
      caps = word.match?(CAPS)
      in_run = previous_caps
      previous_caps = caps
      letters = word.delete("'’")
      if !caps || letters.length < 2 || (!DIVINE.include?(word.split(/['’]/).first) && letters.match?(ROMAN))
        word
      elsif DIVINE.include?(word.split(/['’]/).first) || !in_run
        word[0] + word[1..].downcase
      else
        word.downcase
      end
    end
  end

  def self.spoken_book(name)
    spoken(name.to_s.sub(/\A([123])\s+/) { "#{%w[_ First Second Third][$1.to_i]} " })
  end

  def heading
    "#{self.class.spoken_book(@record.book.name)}, chapter #{@record.chapter}. #{@record.translation.name}."
  end

  def chunk_texts(verses)
    chunks = [ heading.dup ]
    verses.each do |verse|
      text = self.class.spoken(verse.text)
      next if text.empty?
      if chunks.last.length + text.length + 1 > MAX_CHUNK
        chunks << text.dup
      else
        chunks.last << " " << text
      end
    end
    chunks
  end

  def filename
    voice = @record.voice.to_s.split(":").last.to_s.parameterize
    suffix = voice.empty? || voice == "onyx" ? "" : "-#{voice}"
    "#{@record.translation.code}-#{@record.book.osis_code}-#{@record.chapter}#{suffix}.mp3".downcase
  end

  def fail!(error)
    @record.update!(status: :failed, error: error.to_s)
    false
  end
end
