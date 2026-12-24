# Runs an example group inside an example, to assert on how the Catalyst testing hooks treat it.
module SandboxedExampleGroups
  def sandboxed_group(**metadata, &)
    group = RSpec::Core::ExampleGroup.describe("sandboxed group", **metadata, &)
    # A top-level group registers itself, so the runner would run it again as part of the suite.
    RSpec.world.example_groups.delete(group)
    group
  end

  # The result of every example in the group, by its description.
  def sandboxed_results(**metadata, &)
    group = sandboxed_group(**metadata, &)
    group.run(RSpec::Core::NullReporter)
    group.descendant_filtered_examples.to_h { |example| [example.description, example.execution_result] }
  end

  def run_sandboxed_example(**metadata, &block)
    group = sandboxed_group(**metadata) { it("runs", &block) }
    group.run(RSpec::Core::NullReporter)
    group.examples.first.execution_result
  end
end
