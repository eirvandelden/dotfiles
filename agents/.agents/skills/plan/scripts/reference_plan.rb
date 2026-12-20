# Proves that a repository plan rests on an accepted campaign reference plan. Shared by commit-plan
# and deliver, so both refuse the same links. The link is "Reference: ~/.agents/campaigns/<slug>/
# reference-plan.md @ <sha256-12>" in the plan header.
require "digest"
require_relative "plan_critique"
require_relative "plan_metadata"

module ReferencePlan
  LINK = %r{\A~/\.agents/campaigns/([A-Za-z0-9][A-Za-z0-9_-]*)/reference-plan\.md\z}
  FACTS = "## Repository facts".freeze

  module_function

  # Empty when the link holds: the path is "~/.agents/campaigns/<slug>/reference-plan.md" and its
  # File.realpath equals the same path under the real campaigns folder, the first 12 hex digits of
  # its SHA-256 equal the digest, the reference is accepted with a closed critique and has no
  # Reference of its own, the repository plan is accepted, and its body equals the reference body
  # (both without header) once its one "## Repository facts" section is removed. That section sits
  # just before the copied "## Critique", which stays the last section.
  #: (String text, ?home: String) -> Array[String]
  def problems(text, home: Dir.home)
    path, digest = PlanMetadata.reference(text)
    return [ "the plan has no Reference link" ] unless path

    reference, problem = read_reference(path, digest, home)
    return [ problem ] if problem

    reference_problems(reference) + plan_problems(text, reference)
  end

  # [reference text, nil], or [nil, problem].
  #: (String path, String digest, String home) -> [String?, String?]
  def read_reference(path, digest, home)
    slug = path[LINK, 1]
    return [ nil, "the Reference path must be ~/.agents/campaigns/<slug>/reference-plan.md" ] unless slug

    file = File.join(home, path.delete_prefix("~/"))
    return [ nil, "the reference plan #{path} does not exist" ] unless File.file?(file)
    return [ nil, "the reference plan #{path} resolves outside the campaigns folder" ] unless inside_campaigns?(file, home, slug)

    text = File.read(file)
    return [ text, nil ] if Digest::SHA256.hexdigest(text)[0, 12] == digest

    [ nil, "the reference plan changed after the link: digest is not #{digest}" ]
  end

  #: (String file, String home, String slug) -> bool
  def inside_campaigns?(file, home, slug)
    folder = File.realpath(File.join(home, ".agents/campaigns"))
    File.realpath(file) == File.join(folder, slug, "reference-plan.md")
  rescue SystemCallError
    false
  end

  #: (String reference) -> Array[String]
  def reference_problems(reference)
    problems = []
    problems << "the reference plan is not accepted" unless PlanMetadata.accepted?(reference)
    problems << "the reference plan has a Reference of its own" if PlanMetadata.reference(reference)
    problems.concat(PlanCritique.problems(reference).map { |problem| "reference plan: #{problem}" })
  end

  #: (String text, String reference) -> Array[String]
  def plan_problems(text, reference)
    problems = []
    problems << "the plan is not accepted" unless PlanMetadata.accepted?(text)
    problems.concat(PlanCritique.problems(text))
    problems.concat(body_problems(text, reference))
  end

  #: (String text, String reference) -> Array[String]
  def body_problems(text, reference)
    return [ "the plan needs exactly one #{FACTS} section" ] unless text.scan(/^#{FACTS}\s*$/).one?

    without = without_facts(body(text))
    return [ "#{FACTS} must sit just before the copied ## Critique" ] unless without
    return [] if normalize(without) == normalize(body(reference))

    [ "the plan body differs from the reference plan body apart from #{FACTS}" ]
  end

  # The body with the facts section cut out, or nil when it is not directly before "## Critique".
  #: (String body) -> String?
  def without_facts(body)
    match = body.match(/^#{FACTS}[ \t]*\n(?:(?!## ).*\n)*(?=## Critique\s*$)/)
    match && body.sub(match[0], "")
  end

  # Everything after the title and the metadata paragraph.
  #: (String text) -> String
  def body(text)
    lines = text.lines.drop(1).drop_while { |line| line.strip.empty? }
    lines.drop_while { |line| line.match?(PlanMetadata::HEADER_LINE) }.join
  end

  #: (String text) -> String
  def normalize(text)
    text.lines.map(&:rstrip).join("\n").strip
  end
end
