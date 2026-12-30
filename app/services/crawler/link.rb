class Crawler::Link

  class << self
    def extract_from_page(page)
      links = []
      hrefs = find_hrefs_in(page)
      hrefs.each do |value|
        link = new(value, page)
        links << link if link.valid?
      end
      links
    end

    protected

    def find_hrefs_in(page)
      page.nokogiri
          .css('a')
          .map { |node| node['href'] }
          .uniq
          .compact_blank
    end
  end

  attr_reader :value, :found_in_page, :website

  def initialize(value, found_in_page)
    @value = value.to_s.strip
    @found_in_page = found_in_page
    @website = found_in_page.website
  end

  def valid?
    url.present? &&
    (
      url.start_with?(website.root_url) ||
      url.start_with?(website.root_url)
    )
  end

  def website_page
    @website_page ||= website.pages.find_by(url: url)
  end

  def crawled?
    website_page.present?
  end

  def url
    @url ||= relative_params? ? "#{page_url_without_params}#{value}"
                              : value
  end

  def to_s
    "#{url}"
  end

  protected

  # ?pager=2
  def relative_params?
    value.start_with?('?')
  end
  
  # To avoid params infinite concatenation
  # https://www.ekitia.fr/les-nouvelles-dekitia/?pager=2?pager=2
  def page_url_without_params
    found_in_page.url.split('?').first
  end
end