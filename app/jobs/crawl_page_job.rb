class CrawlPageJob < ApplicationJob
  queue_as :default

  def perform(page)
    page.reset_crawled_at!
    crawler = Crawler.new(page.website, start_page: page)
    crawler.crawl
  end
end
