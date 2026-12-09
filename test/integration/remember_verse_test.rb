require "test_helper"

# Re-opening the Bible must restore the exact spot, not just the chapter: the
# verse the reader last opened to is kept on the pane (focus_verse) and marked
# again when the study is shown without a verse in the URL. Opening any verse
# always lands on the whole chapter with that verse marked (ChapterFocus).
class RememberVerseTest < ActionDispatch::IntegrationTest
  setup do
    @kjv = Translation.create!(code: "KJV", name: "King James Version")
    @john = Book.create!(osis_code: "John", name: "John", testament: :new, position: 43, chapter_count: 21)
    (1..36).each { |v| Verse.create!(translation: @kjv, book: @john, chapter: 3, verse_number: v, text: "John 3:#{v}") }

    sign_in_as users(:one)
    @study = users(:one).studies.create!(name: "S", pane_count: 1)
    @pane = @study.panes.first
  end

  # The passage picker / search open a verse as "whole chapter + focus_verse".
  test "opening at a verse remembers it on the pane and marks it" do
    patch study_pane_path(@study, @pane),
          params: { pane: { reference: "John 3", focus_verse: "16", translation_id: @kjv.id } }
    assert_response :success
    assert_equal "John 3", @pane.reload.reference
    assert_equal "16", @pane.focus_verse
    assert_select ".ps-verses[data-verse-focus=?]", "16"
  end

  test "moving to a different reference clears the remembered verse" do
    @pane.update!(reference: "John 3", focus_verse: "16")
    patch study_pane_path(@study, @pane), params: { pane: { reference: "John 4", translation_id: @kjv.id } }
    assert_nil @pane.reload.focus_verse
  end

  test "switching translation on the same chapter keeps the remembered verse" do
    @pane.update!(reference: "John 3", focus_verse: "16")
    patch study_pane_path(@study, @pane), params: { pane: { reference: "John 3", translation_id: @kjv.id } }
    assert_equal "16", @pane.reload.focus_verse
    assert_select ".ps-verses[data-verse-focus=?]", "16"
  end

  test "re-opening the study restores the remembered verse" do
    @pane.update!(reference: "John 3", focus_verse: "16")
    get study_path(@study)
    assert_response :success
    assert_select ".ps-verses[data-verse-focus=?]", "16"
  end

  test "a verse in the URL wins over the remembered one" do
    @pane.update!(reference: "John 3", focus_verse: "16")
    get study_path(@study, verse: "2")
    assert_select ".ps-verses[data-verse-focus=?]", "2"
  end

  test "/read?ref= remembers the verse so the next open restores it" do
    get read_path(ref: "John 3:16", t: "KJV")
    assert_equal "16", @study.reload.panes.first.focus_verse
  end
end
