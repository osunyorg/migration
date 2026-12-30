class CrawlWebsiteJob < ApplicationJob
  queue_as :default

  def perform(website)
    Crawler.new(website)
  end
end
