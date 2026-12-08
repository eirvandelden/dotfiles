# Reads the metadata paragraph of a plan.md. Shared by commit-plan and start-delivery, so both
# agree on what "accepted" and "Delivery: autonomous" mean.
#
# The paragraph is the lines straight after the "# Plan: <title>" line. Only Author, Status,
# Type, Delivery, Codex and Codex review fields at column zero belong to it, so a Markdown example further
# down never grants autonomy. Fields may share a line, separated by ". ". Conflicting Status or
# Delivery values refuse; conflicting Codex values read as no.
module PlanMetadata
  NAMES = "Author|Status|Type|Delivery|Codex review|Codex"
  FIELD = /\A(#{NAMES}): (.*)\z/
  SEPARATOR = /\. (?=(?:#{NAMES}): )/
  HEADER_LINE = /\A(?:#{NAMES}): /
  ACCEPTED = /\Aaccepted(?: \(\d{4}-\d{2}-\d{2}\))?\z/

  module_function

  #: (String text) -> bool
  def accepted?(text)
    statuses = values(fields(header(text)), "Status")
    statuses.one? && statuses.first.match?(ACCEPTED)
  end

  #: (String text) -> bool
  def autonomous?(text)
    values(fields(header(text)), "Delivery") == [ "autonomous" ]
  end

  # Yes only when every value of "Codex" and its legacy name "Codex review" is yes. Missing, no or
  # disagreeing values mean no.
  #: (String text) -> bool
  def codex?(text)
    fields = fields(header(text))
    (values(fields, "Codex") + values(fields, "Codex review")).uniq == [ "yes" ]
  end

  #: (String text) -> String
  def header(text)
    return "" unless text.lines.first&.match?(/\A# Plan: \S/)

    metadata = text.lines.drop(1).drop_while { |line| line.strip.empty? }
    metadata.take_while { |line| line.match?(HEADER_LINE) }.join
  end

  #: (String header) -> Array[[String, String]]
  def fields(header)
    parts = header.lines.flat_map { |line| line.chomp.split(SEPARATOR) }
    parts.filter_map { |part| part.match(FIELD)&.captures }
  end

  #: (Array[[String, String]] fields, String name) -> Array[String]
  def values(fields, name)
    fields.filter_map { |key, value| value.delete_suffix(".") if key == name }.uniq
  end
end
