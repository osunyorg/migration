class CrawlPageJob < ApplicationJob
  queue_as :default

  def perform(page)
    page.reset_crawled_at!
    Crawler.new(page.website, start_page: page)
  end
end
