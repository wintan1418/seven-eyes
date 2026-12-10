class PanesController < ApplicationController
  # Guests may navigate Scripture (reference/translation); only notes require an account.
  allow_unauthenticated_access only: %i[ update ]

  def update
    study = current_study(params[:study_id])
    @pane = study.panes.find(params[:id])

    # The verse the reader is on, remembered on the pane so re-opening the Bible
    # restores the exact spot. "Open at verse" (search, cross-refs, the passage
    # picker's verse grid) sends pane[focus_verse] with the whole-chapter
    # reference. Moving to a different reference without one (typing, Next/Prev)
    # clears it; a translation switch or notes save keeps the reference and so
    # keeps the verse. `focus` is what to mark on this render.
    attrs = pane_params.to_h.symbolize_keys
    focus = @pane.focus_verse
    if attrs.key?(:focus_verse)
      focus = ChapterFocus.clean(attrs[:focus_verse])
      attrs[:focus_verse] = focus
    elsif attrs[:reference].present? && attrs[:reference] != @pane.reference
      focus = attrs[:focus_verse] = nil
    else
      attrs.delete(:focus_verse)
    end

    # The projector / output window mirrors the operator's pane: render the
    # requested reference/translation without touching the saved study.
    if params[:mirror].present?
      @pane.assign_attributes(attrs.except(:notes, :focus_verse))
      return render partial: "panes/pane", locals: { pane: @pane, focus: focus }
    end

    # Writing notes is a "save" — it requires an account however it arrives
    # (the debounced autosave, a keepalive flush, or a full pane form).
    return head(:unauthorized) if writes_notes? && !authenticated?

    sync = nil
    if writes_notes?
      sync = NotesSync.call(pane: @pane, text: attrs[:notes],
                            base_revision: params[:base_revision], edited_at: params[:edited_at])
      @pane.update(attrs.except(:notes))
      response.headers["X-Notes-Revision"] = sync.revision.to_s
    else
      @pane.update(attrs)
    end

    if sync && params[:autosave] && params.key?(:base_revision)
      # A replayed offline edit: say what the notes are now and whether the
      # offline text had to be added below a newer copy.
      render json: { notes: sync.notes, revision: sync.revision, conflict: sync.conflict? }
    elsif params[:autosave]
      head :no_content
    else
      render partial: "panes/pane", locals: { pane: @pane, focus: focus }
    end
  end

  private

  def pane_params
    params.require(:pane).permit(:reference, :translation_id, :notes, :focus_verse)
  end

  def writes_notes?
    params[:pane].respond_to?(:key?) && params[:pane].key?(:notes)
  end
end
