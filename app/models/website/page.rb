# == Schema Information
#
# Table name: website_pages
#
#  id          :uuid             not null, primary key
#  crawled_at  :datetime
#  html        :text
#  migrated_at :datetime
#  title       :string
#  url         :string
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#  group_id    :uuid
#  language_id :uuid             not null
#  parent_id   :uuid
#  website_id  :uuid             not null
#
# Indexes
#
#  index_website_pages_on_group_id     (group_id)
#  index_website_pages_on_language_id  (language_id)
#  index_website_pages_on_parent_id    (parent_id)
#  index_website_pages_on_website_id   (website_id)
#
# Foreign Keys
#
#  fk_rails_...  (group_id => website_groups.id)
#  fk_rails_...  (language_id => website_languages.id)
#  fk_rails_...  (parent_id => website_pages.id)
#  fk_rails_...  (website_id => websites.id)
#
class Website::Page < ApplicationRecord
  belongs_to :website
  belongs_to :language
  belongs_to :group, optional: true
  belongs_to :parent, class_name: "Website::Page", optional: true
  has_many :children, class_name: "Website::Page", foreign_key: :parent_id

  validates :title, :url, :language_id, presence: true

  after_commit :set_group_to_children, if: [:root?, :saved_change_to_group_id?]

  scope :root, -> { where(parent_id: nil) }
  scope :search, -> (query) { where("url ILIKE ?", "%#{sanitize_sql_like(query)}%") }
  scope :ordered_by_url, -> { order(:url) }
  scope :ordered, -> { ordered_by_url }
  scope :migrated, -> { where.not(migrated_at: nil) }

  def migration_identifier
    id
  end

  def strategy
    return unless group
    @strategy ||= group.strategy
  end

  def root?
    !parent_id
  end

  def path
    url.sub(website.url, '')
  end

  def nokogiri
    @nokogiri ||= Nokogiri::HTML(html)
  end

  def migrated!
    self.update_column :migrated_at, Time.current
  end

  def reset_crawled_at!
    self.update_column :crawled_at, nil
  end

  def links
    unless @links
      @links = []
      all_links.each do |link| 
        link.strip!
        if link_is_relative_params?(link)
          # https://www.ekitia.fr/les-nouvelles-dekitia/?pager=2
          @links << link_add_params(link)
        elsif link_whitelisted?(link)
          @links << link
        end
      end
    end
    @links
  end

  def to_s
    path
  end

  protected

  def set_group_to_children
    children.update(group_id: group_id)
  end

  def html_parsed
    @html_parsed ||= Nokogiri::HTML5(html)
  end

  def all_links
    @all_links ||= html_parsed.css('a').map { |node| node["href"] }.compact_blank
  end

  def link_whitelisted?(link)
    link.start_with?(website.root_path) ||
    link.start_with?(website.root_url)
  end

  # ?pager=2
  def link_is_relative_params?(link)
    link.start_with?('?')
  end
  
  def link_add_params(link)
    # To avoid params infinite concatenation
    # https://www.ekitia.fr/les-nouvelles-dekitia/?pager=2?pager=2
    url_clean = url.split('?').first
    "#{url_clean}#{link}"
  end
end
