# The verse the reader last opened to inside the pane's chapter ("16" / "2-4"),
# so re-opening the Bible restores not just the chapter but the exact spot.
# Nil means the whole chapter (no particular verse).
class AddFocusVerseToPanes < ActiveRecord::Migration[8.1]
  def change
    add_column :panes, :focus_verse, :string
  end
end
