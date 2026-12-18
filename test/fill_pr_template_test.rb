#!/usr/bin/env ruby
require "minitest/autorun"
require "fileutils"
require "open3"
require "tmpdir"
require_relative "isolated_git"

# finish fills the work PR template from plan.md before opening
# it for the team, so colleagues see something written for them instead of an
# empty template. A heading is matched by what it asks for, not by its exact
# wording, so any repository's own phrasing still gets filled; a heading
# nothing matches keeps its own text.
class FillPrTemplateTest < Minitest::Test
  WORK_URL = "git@github.com:employer/their-app.git".freeze
  PERSONAL_URL = "git@github.com:eirvandelden/dots.git".freeze
  SCRIPT = File.expand_path("../agents/.agents/skills/finish/scripts/fill-pr-template", __dir__)

  INTENT_SECTIONS = <<~MARKDOWN
    ## Problem

    Claims adjusters cannot see export status without asking engineering.

    ## Proposed outcome

    The export status appears on the claim page within a minute of the run finishing.

  MARKDOWN

  PLAN = <<~MARKDOWN
    # Plan: Claims status export

    Status: accepted.

    ## Files that change

    `app/models/claim.rb`: adds `#export_status`.

    ## Order of work

    1. Write the acceptance test, watch it fail.
    2. Add `#export_status`.

    ## Proof

    - Claims adjusters see export status → `test/system/claim_export_test.rb` `test_shows_export_status`
  MARKDOWN

  PLAN_WITH_DESIGN = <<~MARKDOWN
    # Plan: Claims status export

    Status: accepted.

    ## Design

    ### Domain terms

    - **Export**: a run that sends claims out.

    ### Diagrams

    ```mermaid
    classDiagram
      Claim --> Export
    ```

    ### Signatures

    Not affected: no new public method.

    ### Complexity

    One pass over the claims.

    ### Invariants

    - An export never sends a claim twice.

    ### Alternatives

    - A cron job: rejected, too slow.

    ### Rollout risk

    The queue may back up.

    ## Files that change

    `app/models/claim.rb`: adds `#export_status`.

    ## Order of work

    1. Write the acceptance test, watch it fail.
    2. Add `#export_status`.

    ## Proof

    - Claims adjusters see export status → `test/system/claim_export_test.rb` `test_shows_export_status`
  MARKDOWN

  def setup
    @dir = Dir.mktmpdir
  end

  def teardown
    FileUtils.rm_rf(@dir)
  end

  def test_a_plain_template_gets_its_matching_headings_filled
    output = run_fill(<<~MARKDOWN)
      ## Summary

      _describe what this changes_

      ## Why

      _describe the motivation_

      ## Implementation

      _how did you build it_

      ## Testing

      _how was this verified_
    MARKDOWN

    assert_match(/Claims adjusters cannot see export status/, output)
    assert_match(/export status appears on the claim page/, output)
    refute_match(/_describe what this changes_/, output)
    assert_match(/_how did you build it_/, output)
    assert_match(/_how was this verified_/, output)
    refute_match(%r{app/models/claim\.rb|Write the acceptance test|test_shows_export_status}, output)
  end

  def test_a_checkbox_style_templates_prose_headings_get_filled_but_its_checkboxes_stay
    output = run_fill(<<~MARKDOWN)
      ## What does this PR do?

      TODO

      ## Why is this needed?

      TODO

      ## How was this implemented?

      TODO

      ## Test plan

      - [ ] Added tests
      - [ ] Ran the linter
    MARKDOWN

    assert_match(/Claims adjusters cannot see export status/, output)
    assert_match(/- \[ \] Added tests/, output)
    assert_match(/- \[ \] Ran the linter/, output)
  end

  def test_a_description_heading_is_filled_with_the_summary_text
    output = run_fill(<<~MARKDOWN)
      ## Description

      TODO

      ## What type of change is this?

      - [ ] Bug fix
      - [ ] Feature
    MARKDOWN

    assert_match(/Claims adjusters cannot see export status/, output)
    assert_match(/- \[ \] Bug fix/, output)
    assert_match(/- \[ \] Feature/, output)
  end

  def test_a_what_type_of_change_heading_with_checkboxes_keeps_its_checkboxes
    output = run_fill(<<~MARKDOWN)
      ## Summary

      TODO

      ## What type of change is this?

      - [ ] Bug fix
      - [ ] Feature
    MARKDOWN

    assert_match(/- \[ \] Bug fix/, output)
    assert_match(/- \[ \] Feature/, output)
  end

  def test_a_choice_list_sub_heading_of_a_matched_heading_keeps_its_checkboxes
    output = run_fill(<<~MARKDOWN)
      ## Description

      TODO

      ### Type of change

      - [ ] Bug fix
      - [ ] Feature
    MARKDOWN

    assert_match(/Claims adjusters cannot see export status/, output)
    assert_match(/### Type of change/, output)
    assert_match(/- \[ \] Bug fix/, output)
    assert_match(/- \[ \] Feature/, output)
  end

  def test_a_choice_list_sub_heading_after_a_prose_sub_heading_still_keeps_its_checkboxes
    output = run_fill(<<~MARKDOWN)
      ## Description

      TODO

      ### Notes

      _prose to absorb_

      ### Type of change

      - [ ] Bug fix
      - [ ] Feature
    MARKDOWN

    assert_match(/export status appears on the claim page/, output)
    refute_match(/prose to absorb/, output)
    assert_match(/### Type of change/, output)
    assert_match(/- \[ \] Bug fix/, output)
    assert_match(/- \[ \] Feature/, output)
  end

  def test_a_choice_list_testing_heading_keeps_its_checkboxes_and_gets_no_proof
    output = run_fill(<<~MARKDOWN)
      ## Description

      TODO

      ## Testing

      - [ ] Unit tests added
    MARKDOWN

    assert_match(/Claims adjusters cannot see export status/, output)
    assert_match(/- \[ \] Unit tests added/, output)
    refute_match(/## Proof|test_shows_export_status/, output)
  end

  def test_a_what_does_this_pr_do_heading_is_filled
    output = run_fill(<<~MARKDOWN)
      ## What does this PR do?

      TODO
    MARKDOWN

    assert_match(/Claims adjusters cannot see export status/, output)
  end

  def test_a_what_type_of_change_heading_without_checkboxes_is_still_not_filled
    output = run_fill(<<~MARKDOWN)
      ## What type of change

      Pick one: bug fix, feature, chore.
    MARKDOWN

    assert_match(/Pick one: bug fix, feature, chore\./, output)
  end

  def test_an_empty_fill_keeps_the_template_heading_text
    output = run_fill(<<~MARKDOWN)
      ## How has this been tested?

      Run the suite and click through the page.

      ## Tests

      TODO
    MARKDOWN

    assert_match(/## How has this been tested\?\n\nRun the suite and click through the page\./, output)
    assert_match(/## Tests\n\nTODO/, output)
    refute_match(/test_shows_export_status/, output)
  end

  def test_a_filled_section_ends_with_a_blank_line_before_the_next_heading
    output = run_fill(<<~MARKDOWN)
      ## Why

      _describe the motivation_

      ## Implementation

      _how did you build it_
    MARKDOWN

    assert_match(/without asking engineering\.\n\n## Implementation/, output)
  end

  def test_an_unmatched_heading_among_matched_ones_keeps_its_own_text
    output = run_fill(<<~MARKDOWN)
      ## Summary

      _describe what this changes_

      ## Rollout notes

      _flag or migration to coordinate_

      ## Testing

      _how was this verified_
    MARKDOWN

    assert_match(/Claims adjusters cannot see export status/, output)
    assert_match(/_how was this verified_/, output)
    assert_match(/flag or migration to coordinate/, output)
  end

  def test_an_unmatched_heading_keeps_its_template_text
    output = run_fill(<<~MARKDOWN)
      ## Screenshots

      _attach screenshots here_
    MARKDOWN

    assert_match(/attach screenshots here/, output)
  end

  def test_a_screenshots_slash_showcase_heading_keeps_its_own_text
    output = run_fill(<<~MARKDOWN)
      ## Screenshots / showcase

      _attach screenshots here_
    MARKDOWN

    assert_match(%r{## Screenshots / showcase\n\n_attach screenshots here_}, output)
  end

  def test_a_latest_release_notes_heading_keeps_its_own_text
    output = run_fill(<<~MARKDOWN)
      ## Latest release notes

      _list the changes_
    MARKDOWN

    assert_match(/## Latest release notes\n\n_list the changes_/, output)
  end

  def test_a_sub_heading_under_a_matched_heading_is_not_filled_a_second_time
    output = run_fill(<<~MARKDOWN)
      ## Description

      TODO

      ### Steps to verify

      TODO
    MARKDOWN

    assert_equal(1, output.scan(/export status appears on the claim page/).length)
  end

  def test_a_heading_like_line_inside_a_fenced_code_block_is_not_split_on
    output = run_fill(<<~MARKDOWN)
      ## Summary

      ```sh
      # run this
      echo hello
      ```

      ## Rollout notes

      _flag or migration to coordinate_
    MARKDOWN

    refute_match(/# run this\necho hello/, output)
    assert_match(/flag or migration to coordinate/, output)
  end

  def test_a_template_with_no_matching_headings_gets_summary_alone_appended_when_the_plan_has_no_allowed_subsection
    output = run_fill(<<~MARKDOWN)
      ## Screenshots

      _attach screenshots here_
    MARKDOWN

    assert_match(/\A## Screenshots\n\n_attach screenshots here_/, output)
    assert_match(/## Summary/, output)
    refute_match(/## Why/, output)
    refute_match(/## Implementation/, output)
    refute_match(/## Proof/, output)
    assert_match(/Claims adjusters cannot see export status/, output)
  end

  def test_no_template_produces_summary_alone_when_the_plan_has_no_allowed_subsection
    output = run_fill(nil)

    assert_match(/\A## Summary/, output)
    refute_match(/## Why|## Implementation|## Proof/, output)
    assert_match(/Claims adjusters cannot see export status/, output)
    assert_match(/export status appears on the claim page/, output)
    refute_match(%r{Write the acceptance test|app/models/claim\.rb|test_shows_export_status}, output)
  end

  def test_no_template_produces_summary_and_implementation_when_an_allowed_subsection_has_content
    output = run_fill(nil, plan: PLAN_WITH_DESIGN)

    assert_match(/\A## Summary/, output)
    assert_match(/## Implementation\n\n### Domain terms/, output)
    refute_match(/## Proof/, output)
  end

  def test_a_sub_heading_kept_verbatim_by_a_choice_list_sibling_stays_and_gets_no_proof
    output = run_fill(<<~MARKDOWN)
      ## Description

      TODO

      ### Type of change

      - [ ] Bug fix
      - [ ] Feature

      ### Testing notes

      _describe how you tested this_

      ## Why

      TODO
    MARKDOWN

    assert_match(/### Testing notes\n\n_describe how you tested this_/, output)
    refute_match(/## Proof|test_shows_export_status/, output)
  end

  def test_a_second_heading_of_an_already_filled_category_keeps_its_template_text
    output = run_fill(<<~MARKDOWN)
      ## Summary

      TODO

      ## Description

      _still the template text_
    MARKDOWN

    assert_match(/Claims adjusters cannot see export status/, output)
    assert_match(/## Description\n\n_still the template text_/, output)
  end

  def test_the_plans_design_section_lands_in_the_implementation_part_with_its_mermaid_fence
    output = run_fill(<<~MARKDOWN, plan: PLAN_WITH_DESIGN)
      ## Implementation

      _how did you build it_
    MARKDOWN

    implementation = output[/## Implementation\n\n(.*?)(?=\n\n## |\z)/m, 1]
    assert_match(/### Domain terms/, implementation)
    assert_match(/### Diagrams/, implementation)
    assert_match(/```mermaid\nclassDiagram\n  Claim --> Export\n```/, implementation)
    assert_operator(implementation.index("### Domain terms"), :<, implementation.index("### Diagrams"))
    refute_match(/^## Design$/, output)
  end

  def test_the_plans_design_internals_never_reach_the_body
    output = run_fill(<<~MARKDOWN, plan: PLAN_WITH_DESIGN)
      ## Implementation

      _how did you build it_
    MARKDOWN

    refute_match(/Signatures|Complexity|Invariants|Alternatives|Not affected|One pass|never sends a claim twice|cron job/, output)
  end

  def test_a_design_subsection_off_the_allowlist_stays_out
    output = run_fill(nil, plan: PLAN_WITH_DESIGN)

    refute_match(/Rollout risk|The queue may back up/, output)
  end

  def test_the_plans_proof_and_file_list_never_reach_the_body
    output = run_fill(nil, plan: PLAN_WITH_DESIGN)

    refute_match(%r{Proof|test_shows_export_status|Files that change|app/models/claim\.rb|Order of work|Write the acceptance test}, output)
  end

  def test_an_allowed_title_outside_design_never_reaches_the_body
    plan = <<~MARKDOWN
      # Plan: Claims status export

      Status: accepted.

      ## Design

      ### Rollout risk

      The queue may back up.

      ## Notes

      ### Diagrams

      Stray diagram text.
    MARKDOWN

    output = run_fill(nil, plan: plan)

    refute_match(/Stray diagram text|### Diagrams|## Implementation/, output)
  end

  def test_an_allowed_subsection_keeps_its_deeper_headings_and_stops_at_the_next_peer_heading
    plan = <<~MARKDOWN
      # Plan: Claims status export

      Status: accepted.

      ## Design

      ### Diagrams

      #### Before

      Before text.

      ### Signatures

      Signature text.

      ## Files that change

      `app/models/claim.rb`: adds `#export_status`.
    MARKDOWN

    output = run_fill(nil, plan: plan)

    assert_match(/### Diagrams\n\n#### Before\n\nBefore text\./, output)
    refute_match(/Signature text|app\/models\/claim\.rb/, output)
  end

  HANDOVER = <<~MARKDOWN
    # Handover

    ## Delivered behaviour

    Claims adjusters now see the export status.

    ## Verification

    - pass, tests, suite: `bin/rails test` returned exit 0, 312 runs, 0 failures (at abc1234)

    ## Review

    - Round 1 (claude), reviewed abc1234: no findings.

    ## Limitations

    None recorded.
  MARKDOWN

  def test_without_a_handover_output_is_unchanged
    template = "## Summary\n\n_x_\n\n## Testing\n\n_y_\n"

    assert_equal(run_fill(template), run_fill(template, handover: nil))
    refute_match(/Delivered behaviour/, run_fill(template))
  end

  def test_a_handover_replaces_the_plans_proof_in_the_test_heading
    output = run_fill(<<~MARKDOWN, handover: HANDOVER)
      ## Summary

      _x_

      ## Testing

      _y_
    MARKDOWN

    testing = output[/## Testing\n\n(.*?)\n\n##/m, 1]
    assert_match(/312 runs, 0 failures/, testing)
    refute_match(/test_shows_export_status/, output)
    assert_match(/## Delivered behaviour\n\nClaims adjusters now see the export status\./, output)
    assert_match(/## Review\n\n- Round 1 \(claude\)/, output)
    assert_match(/## Limitations\n\nNone recorded\.\n*\z/, output)
  end

  def test_a_handover_without_a_template_appends_verification_review_and_limitations
    output = run_fill(nil, handover: HANDOVER)

    assert_match(/## Verification\n\n- pass, tests, suite/, output)
    refute_match(/## Proof/, output)
    assert_match(/## Delivered behaviour/, output)
    assert_match(/## Review/, output)
    assert_match(/## Limitations/, output)
    assert_operator(output.index("## Verification"), :<, output.index("## Delivered behaviour"))
  end

  GOLDEN_TEMPLATE = <<~MARKDOWN
    ## Summary

    _x_

    ## Why

    _y_

    ## Implementation

    _how_

    ## Testing

    _t_
  MARKDOWN

  GOLDEN_BODY = <<~'MARKDOWN'
    ## Summary

    Claims adjusters cannot see export status without asking engineering.

    The export status appears on the claim page within a minute of the run finishing.

    ## Why

    Claims adjusters cannot see export status without asking engineering.

    ## Implementation

    ### Domain terms

    - **Export**: a run that sends claims out.

    ### Diagrams

    ```mermaid
    classDiagram
      Claim --> Export
    ```

    ## Testing

    - pass, tests, suite: `bin/rails test` returned exit 0, 312 runs, 0 failures (at abc1234)

    ## Delivered behaviour

    Claims adjusters now see the export status.

    ## Review

    - Round 1 (claude), reviewed abc1234: no findings.

    ## Limitations

    None recorded.
  MARKDOWN

  def test_a_personal_body_matches_the_golden_output
    assert_equal(GOLDEN_BODY, run_fill(GOLDEN_TEMPLATE, plan: PLAN_WITH_DESIGN, handover: HANDOVER))
  end

  def test_a_personal_origin_and_no_origin_give_the_same_body
    assert_equal(run_fill(GOLDEN_TEMPLATE, plan: PLAN_WITH_DESIGN), run_fill(GOLDEN_TEMPLATE, plan: PLAN_WITH_DESIGN, origin: PERSONAL_URL))
  end

  def test_on_work_a_why_heading_takes_the_problem_out_of_the_summary
    output = run_fill("## Summary\n\n_x_\n\n## Why\n\n_y_\n", origin: WORK_URL)

    assert_match(/## Summary\n\nThe export status appears on the claim page within a minute of the run finishing\.\n\n## Why\n\nClaims adjusters cannot see/, output)
    assert_equal(1, output.scan("Claims adjusters cannot see export status").length)
  end

  def test_on_work_without_a_why_heading_the_summary_keeps_problem_and_outcome
    output = run_fill("## Summary\n\n_x_\n", origin: WORK_URL)

    assert_match(/## Summary\n\nClaims adjusters cannot see export status[^\n]*\n\nThe export status appears/, output)
    assert_equal(1, output.scan("Claims adjusters cannot see export status").length)
  end

  def test_on_work_without_a_template_no_implementation_part_is_appended
    output = run_fill(nil, plan: PLAN_WITH_DESIGN, origin: WORK_URL)

    assert_match(/\A## Summary/, output)
    refute_match(/## Implementation/, output)
  end

  def test_on_work_no_design_subsection_reaches_the_body
    output = run_fill("## Summary\n\n_x_\n\n## Implementation\n\n_how_\n", plan: PLAN_WITH_DESIGN, origin: WORK_URL)

    refute_match(/Domain terms|Diagrams|mermaid|Claim --> Export/, output)
    assert_match(/_how_/, output)
  end

  def test_on_work_a_why_sub_heading_absorbed_under_summary_keeps_the_problem_in_the_summary
    output = run_fill("## Summary\n\n_x_\n\n### Why\n\n_y_\n", origin: WORK_URL)

    assert_equal(1, output.scan("Claims adjusters cannot see export status").length)
    assert_match(/## Summary\n\nClaims adjusters cannot see export status/, output)
  end

  def test_on_work_a_choice_list_why_heading_keeps_the_problem_in_the_summary
    output = run_fill("## Summary\n\n_x_\n\n## Why\n\n- [ ] Bug\n- [ ] Feature\n", origin: WORK_URL)

    assert_match(/## Summary\n\nClaims adjusters cannot see export status/, output)
    assert_match(/- \[ \] Bug/, output)
    assert_equal(1, output.scan("Claims adjusters cannot see export status").length)
  end

  private

  # Runs the script in a fresh directory. origin: nil is no git repository; a URL is a repository
  # with that origin. The temporary HOME lists WORK_URL's repository as a work repository.
  def run_fill(template, plan: PLAN, handover: nil, origin: nil)
    @runs = @runs.to_i + 1
    run_dir = File.join(@dir, "run#{@runs}")
    FileUtils.mkdir_p(run_dir)
    prepare_origin(run_dir, origin)
    plan_path = write("plan.md", plan.sub("## ", "#{INTENT_SECTIONS}## "))
    template_path = template.nil? ? "" : write("template.md", template)
    extra = handover ? [ write("handover.md", handover) ] : []

    stdout, stderr, status = Open3.capture3(script_environment, SCRIPT, template_path, plan_path, *extra, chdir: run_dir)
    assert(status.success?, stderr)
    stdout
  end

  def prepare_origin(run_dir, origin)
    return unless origin

    system("git", "init", "-q", run_dir, exception: true)
    system("git", "-C", run_dir, "remote", "add", "origin", origin, exception: true)
  end

  def script_environment
    home = File.join(@dir, "home")
    FileUtils.mkdir_p(File.join(home, ".claude"))
    File.write(File.join(home, ".claude", "consent-guard-allowed-remotes.txt"), "employer/their-app\n")
    { "HOME" => home, "GIT_DIR" => nil, "GIT_WORK_TREE" => nil }
  end

  def write(name, content)
    path = File.join(@dir, name)
    File.write(path, content)
    path
  end
end
