class Crawler::Resource
  attr_reader :url_or_path, :website, :language, :parent, :started_at

  def initialize(url_or_path:, website:, language: nil, parent: nil, started_at:)
    @url_or_path = url_or_path
    @website = website
    # When no language is given, it will try to guess
    @language = language
    @parent = nil
    @started_at = started_at
  end

  def crawl!
    return false unless should_crawl?
    puts "Crawling #{uri.to_s} in 1 second."
    sleep 1
    page.assign_attributes(
      title: title,
      html: html,
      language_id: language.id,
      parent_id: parent&.id,
      crawled_at: Time.current
    )
    page.save
  end

  def whitelisted_links
    unless @whitelisted_links
      @whitelisted_links = []
      links.each do |link| 
        link.strip!
        if link_params?(link)
          # https://www.ekitia.fr/les-nouvelles-dekitia/?pager=2
          link_with_params = link_add_params(link)
          @whitelisted_links << link_with_params
        elsif link_whitelisted?(link)
          @whitelisted_links << link
        end
      end
    end
    @whitelisted_links
  end

  protected

  def uri
    @uri ||= url_or_path.start_with?('http')  ? URI.parse(url_or_path)
                                              : URI.join(website.url, url_or_path)
  end

  def page
    @page ||= website.pages.where(url: uri.to_s).first_or_initialize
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
    page.crawled_at.nil? ||
    # Old crawl, not in this batch, refresh it
    page.crawled_at < started_at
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

  def links
    @links ||= html_parsed.css('a').map { |node| node["href"] }.compact_blank
  end

  def link_whitelisted?(link)
    link.start_with?(website.root_path) ||
    link.start_with?(website.root_url)
  end

  # ?pager=2
  def link_params?(link)
    link.start_with?('?')
  end
  
  def link_add_params(link)
    # To avoid params infinite concatenation
    # https://www.ekitia.fr/les-nouvelles-dekitia/?pager=2?pager=2
    uri_clean = uri.to_s.split('?').first
    "#{uri_clean}#{link}"
  end
end