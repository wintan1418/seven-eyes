require "test_helper"

# The public pages that explain BiblioRata: the landing page's chapters and the
# page about projection.
class ProjectionPageTest < ActionDispatch::IntegrationTest
  test "the projection page is public and says it is free for now" do
    get projection_path
    assert_response :success
    assert_select ".mk-open .mk-badge", /Free for now/
    assert_select "h1", /Put the Word/
    assert_select "a[href=?]", read_path(present: 1), minimum: 2
    assert_select "a[href=?]", guide_path(anchor: "preaching")
    assert_select ".mk-shot img[src='/marketing/console.jpg']"
    assert_select ".mk-numeral", 7
    assert_select ".mk-keys li", 5
    assert_includes response.body, "What does it cost?"
    %w[console.jpg looks-tab.jpg song-bank.jpg follow-code.jpg follow-phone.jpg art-sermon.webp art-synagogue.webp art-boat.webp].each do |file|
      assert File.exist?(Rails.root.join("public/marketing", file)), "missing #{file}"
    end
  end

  test "the footer links to giving only when giving is open" do
    get projection_path
    assert_select ".mk-foot a[href=?]", give_path, GivingController.public? ? 1 : 0
  end

  test "the build credit is a card that opens in place, on both public pages" do
    [ root_path, projection_path ].each do |path|
      get path
      assert_select ".mk-foot button[data-testid=built-by][data-action='build-credit#open']", "Oluwadare Technology Ltd"
      assert_select ".mk-foot dialog.ocr-card .ocr-facts dd", "Juwon Oluwadare"
      assert_select ".mk-foot p dialog", 0, "a paragraph cannot hold the dialog"
    end
  end

  test "the landing page shows each part with a real screenshot and links to projection" do
    get root_path
    assert_response :success
    assert_select ".mk-open h1", /The Word/
    assert_select ".mk-read .mk-theme", 3
    assert_select ".mk-study .mk-plate img[src='/marketing/art-scribe.webp']"
    assert_select ".mk-preach .mk-badge", /Free for now/
    assert_select "a[href=?]", projection_path, minimum: 2
    %w[art-light.webp art-scribe.webp art-preaching.webp reader.jpg console.jpg].each do |file|
      assert File.exist?(Rails.root.join("public/marketing", file)), "missing #{file}"
    end
    assert_select ".mk-apps a[href=?]", NativeAppHelper::ANDROID_STORE_URL
    assert_includes response.body, "public domain or openly licensed"
    assert_not_includes response.body, "all public domain"
    assert_not_includes response.body, "sepia"
  end

  test "Open the console goes straight into preach mode" do
    get read_path(present: 1)
    assert_response :redirect
    assert_match(/present=1/, response.location)
    get read_path
    assert_no_match(/present=/, response.location)
  end
end

class TranslationCountsTest < ActionDispatch::IntegrationTest
  test "a translation held back for its licence is not counted on the public pages" do
    offered = Translation.available.count
    Translation.create!(code: "NET", name: "NET Bible", license: "restricted", verse_count: 31_085)
    assert_equal offered, Translation.available.count

    Rails.cache.clear
    get projection_path
    assert_includes response.body, "#{offered} translations"
  end
end
