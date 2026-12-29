class Crawler
  attr_reader :website, :started_at

  def initialize(website, start_page: nil)
    @website = website
    if start_page.nil?
      @start_path = website.root_path
    else
      raise ArgumentError, "start_page must belongs to website" if start_page.website_id != website.id
      @start_path = start_page.path
    end
  end

  def crawl
    return unless website.default_language
    @started_at = Time.current
    crawl_page(@start_path)
    crawl_translations unless website.monolingual?
  end

  protected

  def crawl_page(url_or_path)
    resource = Crawler::Resource.new(
      url_or_path: url_or_path,
      website: website,
      started_at: started_at
    )
    if resource.crawl!
      resource.whitelisted_links.each do |link|
        crawl_page(link)
      end
    end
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
