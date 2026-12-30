class Crawler::Resource
  attr_reader :url_or_path, :website, :language, :parent

  def initialize(url_or_path:, website:, language: nil, parent: nil)
    @url_or_path = url_or_path
    @website = website
    # When no language is given, it will try to guess
    @language = language
    @parent = nil
  end

  def crawl!
    if should_crawl?
      puts "[Crawler::Resource] Crawling #{uri.to_s}"
      sleep 1
      page.assign_attributes(
        title: title,
        html: html,
        language_id: language.id,
        parent_id: parent&.id,
        crawled_at: Time.current
      )
      page.save
    else
      puts "[Crawler::Resource] Ignoring #{uri.to_s}"
    end
  end

  def page
    @page ||= website.pages.where(url: uri.to_s).first_or_initialize
  end

  protected

  def uri
    @uri ||= url_or_path.start_with?('http')  ? URI.parse(url_or_path)
                                              : URI.join(website.url, url_or_path)
  end

  def should_crawl?
    language.present? &&
    should_create_page? &&
    should_load_uri? &&
    response_valid?
  end

  def should_create_page?
    # New page
    page.new_record? ||
    # Old page never crawled
    page.crawled_at.nil?
  end

  def should_load_uri?
    head.is_a?(Net::HTTPSuccess) &&
    head['Content-Type']&.include?('text/html')
  end

  def head
    @head ||= Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https") do |http|
      http.head(uri.request_uri)
    end
  end

  def response
    @response ||= Net::HTTP.get_response(uri)
  end

  def response_valid?
    response.is_a?(Net::HTTPSuccess) &&
    response['Content-Type']&.include?('text/html')
  end

  def html
    @html ||= response.body
  end

  def html_parsed
    @html_parsed ||= Nokogiri::HTML5(html)
  end

  def title 
    @title ||= html_parsed.title.strip || '-'
  end

  def language
    unless @language
      if website.monolingual?
        @language = website.default_language
      else
        @language = website.languages.find_by(iso_code: language_iso_code)
        return if language.nil?
      end
    end
    @language
  end

  # Works only for paths like /fr/* or /en/*
  def language_iso_code
    @language_iso_code ||= uri.path.split('/')[1]
  end
end