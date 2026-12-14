# /projection: what the preaching and big-screen side does, for pastors and
# church media teams deciding whether to use it. Public.
class ProjectionController < ApplicationController
  allow_unauthenticated_access

  def show
    @translation_count = Translation.available.count
  end
end
