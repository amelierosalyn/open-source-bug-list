class HomeController < ApplicationController
  def show
    return unless Rails.root.join("public/bug-directory/index.html").file?

    redirect_to "/bug-directory/"
  end
end
