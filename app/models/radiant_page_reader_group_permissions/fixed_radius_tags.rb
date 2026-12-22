module RadiantPageReaderGroupPermissions
  # Keeps a limited user from using Radius tags (Dean, 23 December 2026): the
  # tags their pages need come from a layout or a page above, which
  # administrators and designers look after. Tags one of them has put in a
  # part stay as they are, and the text around them can be changed.
  #
  # Radiant reads tags from page parts, but not from titles or fields.
  module FixedRadiusTags
    extend ActiveSupport::Concern

    TAGS = Radius::Scanner.new.scanner_regex("r")

    # The tags in a text as Radiant would read them, in order.
    def self.in(text) = text.to_s.gsub(TAGS).to_a

    included { validate :radius_tags_unchanged, if: :radius_tags_fixed? }

    # Not a setter, which the page form's attributes could reach.
    def fix_radius_tags! = @radius_tags_fixed = true
    def radius_tags_fixed? = !!@radius_tags_fixed

    # The parts with other tags than they were saved with.
    def parts_with_changed_tags
      saved = ::PagePart.where(page_id: id).index_by(&:id)
      parts.to_a.reject(&:marked_for_destruction?).select do |part|
        FixedRadiusTags.in(part.content) != FixedRadiusTags.in(saved[part.id]&.content)
      end
    end

    private

    def radius_tags_unchanged
      parts_with_changed_tags.each do |part|
        errors.add(:radius_tags, I18n.t("radiant_page_reader_group_permissions.radius_tags_denied", part: part.name))
      end
    end
  end
end
