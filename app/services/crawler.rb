class Crawler
  attr_reader :website, :start_page

  def initialize(website, start_page: nil)
    @website = website
    @start_page = start_page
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
    resource = Crawler::Resource.new(
      url_or_path: url_or_path,
      website: website
    )
    resource.crawl!
    page = resource.page
    return if page.nil?
    page.links.each do |link|
      next if website.pages.where(url: link).exists?
      crawl_page(link)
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
