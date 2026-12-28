module PracticesHelper
  # Shows `text in backticks` as code; everything else is escaped.
  def with_code(text)
    parts = text.to_s.split(/`([^`]+)`/)
    safe_join(parts.each_with_index.map { |part, i| i.odd? ? tag.code(part) : part })
  end
end
