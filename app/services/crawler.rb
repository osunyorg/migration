class Crawler
  attr_reader :website, :start_page, :urls_crawled, :page_ids_with_links_analyzed

  def initialize(website, start_page: nil)
    @website = website
    @start_page = start_page
    @urls_crawled = []
    @page_ids_with_links_analyzed = []
    crawl
  end

  protected

  def crawl
    return unless website.default_language
    crawl_page(start_path)
    return if website.monolingual?
    crawl_translations
  end

  def start_path
    @start_path ||= start_page.nil? ? website.root_path
                                    : start_page.path
  end

  def crawl_page(url_or_path)
    return if crawled_url?(url_or_path)
    crawled_url!(url_or_path)
    puts "[Crawler] crawl_page #{url_or_path}"
    resource = Crawler::Resource.new(
      url_or_path: url_or_path,
      website: website
    )
    resource.crawl!
    analyze_page_links(resource.page)
  end

  def crawled_url!(url)
    urls_crawled << url
  end

  def crawled_url?(url)
    url.in?(urls_crawled)
  end

  def analyze_page_links(page)
    return if page.nil? || analyzed_page_links?(page)
    analyzed_page_links!(page)
    puts "[Crawler] analyze_page_links #{page.url}"
    links = Crawler::Link.extract_from_page(page)
    links.each do |link|
      # Infinite loop
      next if link.website_page == page
      puts "[Crawler] analyze_page_links link #{link.to_s}"
      if link.crawled?
        puts "[Crawler] analyze_page_links recursive link analyzis #{link.website_page.url}"
        analyze_page_links(link.website_page)
      else
        crawl_page(link.to_s)
      end
    end
  end

  def analyzed_page_links!(page)
    page_ids_with_links_analyzed << page.id
  end

  def analyzed_page_links?(page)
    page.id.in?(page_ids_with_links_analyzed)
  end

  def crawl_translations
    languages = website.languages_except_default
    website.pages.where(language: default_language).each do |page|
      languages.each do |language|
        crawl_page_translation(page, language)
      end
    end
  end

  def crawl_page_translation(parent, language)
    translation_url = parent.url.gsub(
      website.root_url,
      website.root_url(language: language)
    )
    resource = Crawler::Resource.new(
      url_or_path: translation_url,
      website: website,
      language: language,
      started_at: started_at,
      parent: parent
    )
    resource.crawl!
  end
end
